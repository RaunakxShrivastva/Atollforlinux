"""Encrypted AES-256-GCM storage for Glance-Linux face identities and settings.

Stores multiple toggleable identities (id, name, enabled, 9-direction 512-dim ArcFace
embeddings) encrypted at rest with a 256-bit key in the system keyring. Never writes
raw camera frames to disk.
"""

from __future__ import annotations

import base64
import json
import os
import uuid
from dataclasses import asdict, dataclass, field
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, List, Optional

import keyring
import numpy as np
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

KEYRING_SERVICE = "atoll-glance"
KEYRING_ACCOUNT = "master-key-v1"
DATA_DIR = Path.home() / ".local" / "share" / "atoll-glance"
STORE_FILE = DATA_DIR / "face-identities.enc"
FALLBACK_KEY_FILE = DATA_DIR / ".keyring_fallback"

ENROLLMENT_POSES = [
    "center",
    "left",
    "topLeft",
    "top",
    "topRight",
    "right",
    "bottomRight",
    "bottom",
    "bottomLeft",
]


@dataclass
class FaceSample:
    embedding: List[float]
    pose: Optional[str] = None
    captured_at: str = field(default_factory=lambda: datetime.now(timezone.utc).isoformat())
    quality: Optional[float] = None


@dataclass
class FaceIdentity:
    id: str
    name: str
    samples: List[FaceSample]
    model_id: str = "buffalo_s"
    embedding_dim: int = 512
    created_at: str = field(default_factory=lambda: datetime.now(timezone.utc).isoformat())
    enabled: bool = True

    def template(self) -> Optional[np.ndarray]:
        """Return L2-normalized average 512-dim template across all samples."""
        if not self.samples:
            return None
        vecs = np.array([s.embedding for s in self.samples], dtype=np.float32)
        mean_vec = np.mean(vecs, axis=0)
        norm = float(np.linalg.norm(mean_vec))
        if norm < 1e-6:
            return None
        return mean_vec / norm


@dataclass
class GlanceConfig:
    face_unlock_enabled: bool = True
    fingerprint_unlock_enabled: bool = True
    match_threshold: float = 0.63
    liveness_mode: str = "light"  # "off" | "light" | "heavy"
    edge_light_enabled: bool = True
    edge_light_threshold: float = 0.28
    edge_light_sensitivity: str = "normal"  # "normal" | "sensitive"
    trusted_ssids: List[str] = field(default_factory=list)
    trusted_places_enabled: bool = False
    places_show_lock_notice: bool = True
    trigger_on_wake: bool = True
    trigger_on_lock: bool = True
    trigger_on_space: bool = False
    farther_distance: bool = False
    play_unlock_sound: bool = True
    animation_color: str = "#3499FF"
    unlock_animation_style: str = "original"  # "original" | "minimal"
    default_camera_index: int = 0
    builtin_display_camera_index: int = -1
    external_display_camera_index: int = -1
    preferred_display_name: str = "Main Display"
    auto_lock_days: int = 30


class SecureFaceStore:
    """AES-256-GCM encrypted store backed by system keyring."""

    def __init__(self, store_path: Path = STORE_FILE) -> None:
        self.store_path = store_path
        DATA_DIR.mkdir(parents=True, exist_ok=True)

    def _get_or_create_key(self) -> bytes:
        # 1. Try system keyring (GNOME Keyring / KWallet via SecretService)
        try:
            b64 = keyring.get_password(KEYRING_SERVICE, KEYRING_ACCOUNT)
            if b64:
                key = base64.urlsafe_b64decode(b64.encode("ascii"))
                if len(key) == 32:
                    return key
            key = AESGCM.generate_key(bit_length=256)
            keyring.set_password(
                KEYRING_SERVICE,
                KEYRING_ACCOUNT,
                base64.urlsafe_b64encode(key).decode("ascii"),
            )
            return key
        except Exception:
            # 2. Headless/restricted fallback with strict 0600 permissions
            if FALLBACK_KEY_FILE.exists():
                raw = FALLBACK_KEY_FILE.read_bytes()
                if len(raw) == 32:
                    return raw
            key = AESGCM.generate_key(bit_length=256)
            fd = os.open(FALLBACK_KEY_FILE, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
            with os.fdopen(fd, "wb") as f:
                f.write(key)
            return key

    def load_state(self) -> Dict:
        if not self.store_path.exists():
            return {"identities": [], "config": asdict(GlanceConfig())}
        blob = self.store_path.read_bytes()
        if len(blob) < 13:
            raise ValueError("Corrupted encrypted store")
        nonce, ciphertext = blob[:12], blob[12:]
        key = self._get_or_create_key()
        plaintext = AESGCM(key).decrypt(nonce, ciphertext, None)
        return json.loads(plaintext.decode("utf-8"))

    def save_state(self, state: Dict) -> None:
        key = self._get_or_create_key()
        nonce = os.urandom(12)
        plaintext = json.dumps(state, separators=(",", ":")).encode("utf-8")
        ciphertext = AESGCM(key).encrypt(nonce, plaintext, None)
        tmp = self.store_path.with_suffix(".tmp")
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "wb") as f:
            f.write(nonce + ciphertext)
        os.replace(tmp, self.store_path)

    def list_identities(self) -> List[FaceIdentity]:
        data = self.load_state()
        out: List[FaceIdentity] = []
        for item in data.get("identities", []):
            samples = [FaceSample(**s) for s in item.get("samples", [])]
            out.append(
                FaceIdentity(
                    id=item["id"],
                    name=item["name"],
                    samples=samples,
                    model_id=item.get("model_id", "buffalo_s"),
                    embedding_dim=item.get("embedding_dim", 512),
                    created_at=item.get("created_at", ""),
                    enabled=item.get("enabled", True),
                )
            )
        return out

    def save_identities(self, identities: List[FaceIdentity]) -> None:
        data = self.load_state()
        data["identities"] = [
            {
                "id": ident.id,
                "name": ident.name,
                "samples": [asdict(s) for s in ident.samples],
                "model_id": ident.model_id,
                "embedding_dim": ident.embedding_dim,
                "created_at": ident.created_at,
                "enabled": ident.enabled,
            }
            for ident in identities
        ]
        self.save_state(data)

    def add_identity(self, name: str, samples: List[FaceSample], model_id: str = "buffalo_s") -> FaceIdentity:
        identities = self.list_identities()
        ident = FaceIdentity(
            id=str(uuid.uuid4()),
            name=name,
            samples=samples,
            model_id=model_id,
            embedding_dim=512,
            enabled=True,
        )
        identities.append(ident)
        self.save_identities(identities)
        return ident

    def set_identity_enabled(self, identity_id: str, enabled: bool) -> bool:
        identities = self.list_identities()
        for ident in identities:
            if ident.id == identity_id:
                ident.enabled = enabled
                self.save_identities(identities)
                return True
        return False

    def rename_identity(self, identity_id: str, new_name: str) -> bool:
        clean = (new_name or "").strip()
        if not clean:
            return False
        identities = self.list_identities()
        for ident in identities:
            if ident.id == identity_id:
                ident.name = clean
                self.save_identities(identities)
                return True
        return False

    def delete_identity(self, identity_id: str) -> bool:
        identities = self.list_identities()
        kept = [i for i in identities if i.id != identity_id]
        if len(kept) == len(identities):
            return False
        self.save_identities(kept)
        return True

    def load_config(self) -> GlanceConfig:
        data = self.load_state()
        cfg = data.get("config", {})
        return GlanceConfig(**{k: v for k, v in cfg.items() if k in GlanceConfig.__dataclass_fields__})

    def save_config(self, config: GlanceConfig) -> None:
        data = self.load_state()
        data["config"] = asdict(config)
        self.save_state(data)

    def clear_all_data(self) -> None:
        """Delete encrypted embeddings store and remove encryption key from keyring."""
        if self.store_path.exists():
            self.store_path.unlink()
        if FALLBACK_KEY_FILE.exists():
            FALLBACK_KEY_FILE.unlink()
        try:
            keyring.delete_password(KEYRING_SERVICE, KEYRING_ACCOUNT)
        except Exception:
            pass
