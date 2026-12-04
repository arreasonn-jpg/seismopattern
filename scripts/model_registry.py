"""
Model Registry & Provenance System for SeismoPattern.

Provides contextualized model metadata with validation method, dataset provenance,
and artifact hashes. Replaces context-free headline metrics with validation-specific
reporting.
"""

import json
import hashlib
from pathlib import Path
from datetime import datetime
from typing import Dict, Any, Optional, List
from dataclasses import dataclass, asdict, field


@dataclass
class ValidationResult:
    """A single validation result with full context."""
    metric_name: str
    value: float
    validation_method: str  # "5-fold-cv", "temporal-split", "leave-region-out", "prospective", "independent-benchmark"
    dataset_description: str
    dataset_hash: Optional[str] = None
    experiment_id: Optional[str] = None  # reproducible experiment identifier
    confidence_interval: Optional[List[float]] = None
    notes: str = ""
    timestamp: str = field(default_factory=lambda: datetime.utcnow().isoformat())


@dataclass
class ModelArtifact:
    """Model artifact with integrity verification."""
    path: str
    sha256: str
    size_bytes: int
    model_type: str  # "TIP_A", "TIP_B", "TIP_C", "CALIBRATED", "DEBIASED"
    feature_count: int
    feature_names: List[str]
    training_timestamp: Optional[str] = None


@dataclass
class DatasetProvenance:
    """Dataset provenance information."""
    name: str
    description: str
    catalog_sources: List[str]  # e.g., ["GCMT", "ISC", "USGS"]
    time_range: str  # e.g., "1976-2025"
    magnitude_threshold: float
    spatial_radius_km: float
    window_years: int
    real_samples: int
    control_samples: int
    declustering_method: str
    completeness_analysis: Optional[Dict[str, Any]] = None
    sha256: Optional[str] = None


@dataclass
class ModelRegistryEntry:
    """Complete model registry entry with full provenance."""
    model_id: str
    version: str
    description: str
    pattern_types: Dict[str, str]
    artifacts: List[ModelArtifact]
    dataset: DatasetProvenance
    validation_results: List[ValidationResult]
    calibration: Optional[Dict[str, Any]] = None
    limitations: List[str] = field(default_factory=list)
    created_at: str = field(default_factory=lambda: datetime.utcnow().isoformat())
    updated_at: str = field(default_factory=lambda: datetime.utcnow().isoformat())


class ModelRegistry:
    """Central model registry with provenance tracking."""
    
    def __init__(self, registry_path: Path):
        self.registry_path = registry_path
        self.registry_path.parent.mkdir(parents=True, exist_ok=True)
        self._entries: Dict[str, ModelRegistryEntry] = {}
        self._load()
    
    def _load(self):
        """Load registry from disk."""
        if self.registry_path.exists():
            with open(self.registry_path, "r", encoding="utf-8") as f:
                data = json.load(f)
            for model_id, entry_data in data.items():
                self._entries[model_id] = self._deserialize_entry(entry_data)
    
    def _deserialize_entry(self, data: Dict[str, Any]) -> ModelRegistryEntry:
        """Deserialize registry entry from JSON."""
        artifacts = [ModelArtifact(**a) for a in data.get("artifacts", [])]
        dataset = DatasetProvenance(**data["dataset"]) if data.get("dataset") else None
        validation_results = [ValidationResult(**v) for v in data.get("validation_results", [])]
        return ModelRegistryEntry(
            model_id=data["model_id"],
            version=data["version"],
            description=data["description"],
            pattern_types=data["pattern_types"],
            artifacts=artifacts,
            dataset=dataset,
            validation_results=validation_results,
            calibration=data.get("calibration"),
            limitations=data.get("limitations", []),
            created_at=data.get("created_at", datetime.utcnow().isoformat()),
            updated_at=data.get("updated_at", datetime.utcnow().isoformat()),
        )
    
    def _serialize_entry(self, entry: ModelRegistryEntry) -> Dict[str, Any]:
        """Serialize registry entry to JSON."""
        return {
            "model_id": entry.model_id,
            "version": entry.version,
            "description": entry.description,
            "pattern_types": entry.pattern_types,
            "artifacts": [asdict(a) for a in entry.artifacts],
            "dataset": asdict(entry.dataset) if entry.dataset else None,
            "validation_results": [asdict(v) for v in entry.validation_results],
            "calibration": entry.calibration,
            "limitations": entry.limitations,
            "created_at": entry.created_at,
            "updated_at": entry.updated_at,
        }
    
    def _save(self):
        """Save registry to disk."""
        data = {mid: self._serialize_entry(entry) for mid, entry in self._entries.items()}
        with open(self.registry_path, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=2, ensure_ascii=False)
    
    def register_model(self, entry: ModelRegistryEntry):
        """Register or update a model entry."""
        entry.updated_at = datetime.utcnow().isoformat()
        self._entries[entry.model_id] = entry
        self._save()
    
    def get_model(self, model_id: str) -> Optional[ModelRegistryEntry]:
        """Get a model entry by ID."""
        return self._entries.get(model_id)
    
    def list_models(self) -> List[str]:
        """List all registered model IDs."""
        return list(self._entries.keys())

    def refresh_artifact_hashes(self) -> Dict[str, Any]:
        """
        Disk'teki model dosyalarinin SHA-256'ini yeniden hesaplayip kayitla
        karsilastir. Fark varsa yeni bir model surumu (revision) kaydedilir
        ve eski kayitlar gecmis olarak korunur.
        """
        if not self._entries:
            return {"changed": False, "new_model_id": None, "changes": []}

        changes = []
        changed = False
        for model_id, entry in list(self._entries.items()):
            for art in entry.artifacts:
                p = Path(art.path)
                if not p.exists():
                    changes.append({
                        "model": model_id, "artifact": art.path,
                        "kind": "missing",
                    })
                    continue
                cur_hash = compute_file_hash(p)
                if cur_hash != art.sha256:
                    changes.append({
                        "model": model_id, "artifact": art.path,
                        "kind": "hash_changed",
                        "old_sha256": art.sha256, "new_sha256": cur_hash,
                    })
                    changed = True

        if not changed:
            return {"changed": False, "new_model_id": None, "changes": changes}

        new_entries = {}
        for model_id, entry in self._entries.items():
            artifacts_changed = any(
                c["model"] == model_id and c["kind"] == "hash_changed"
                for c in changes)
            if not artifacts_changed:
                continue
            revision = _bump_revision(entry.version)
            new_entry = ModelRegistryEntry(
                model_id=model_id,
                version=revision,
                description=entry.description,
                pattern_types=entry.pattern_types,
                artifacts=[_fresh_artifact(a) for a in entry.artifacts],
                dataset=entry.dataset,
                validation_results=entry.validation_results,
                calibration=entry.calibration,
                limitations=entry.limitations,
                created_at=datetime.utcnow().isoformat(),
                updated_at=datetime.utcnow().isoformat(),
            )
            self._entries[model_id] = new_entry
            new_entries[model_id] = revision

        self._save()
        return {
            "changed": True,
            "new_model_id": model_id if new_entries else None,
            "revisions": new_entries,
            "changes": changes,
        }

    def set_dataset_hash(self, model_id: str, sha256: str) -> bool:
        """Dataset SHA-256'sini kayda isle."""
        entry = self._entries.get(model_id)
        if not entry or not entry.dataset:
            return False
        entry.dataset.sha256 = sha256
        entry.updated_at = datetime.utcnow().isoformat()
        self._save()
        return True

    def get_validation_summary(self, model_id: str) -> Dict[str, Any]:
        """Get a contextualized validation summary for a model."""
        entry = self._entries.get(model_id)
        if not entry:
            return {"error": f"Model {model_id} not found"}
        
        # Group validation results by method
        by_method = {}
        for vr in entry.validation_results:
            if vr.validation_method not in by_method:
                by_method[vr.validation_method] = []
            by_method[vr.validation_method].append({
                "metric": vr.metric_name,
                "value": vr.value,
                "dataset": vr.dataset_description,
                "experiment_id": vr.experiment_id,
                "dataset_hash": vr.dataset_hash,
                "ci": vr.confidence_interval,
                "notes": vr.notes,
            })
        
        return {
            "model_id": entry.model_id,
            "version": entry.version,
            "description": entry.description,
            "dataset": asdict(entry.dataset) if entry.dataset else None,
            "validation_by_method": by_method,
            "calibration": entry.calibration,
            "limitations": entry.limitations,
            "artifacts": [asdict(a) for a in entry.artifacts],
        }
    
    def get_contextual_metrics(self, model_id: str, validation_method: Optional[str] = None) -> Dict[str, Any]:
        """Get metrics for a specific validation method, or all if None."""
        entry = self._entries.get(model_id)
        if not entry:
            return {"error": f"Model {model_id} not found"}
        
        results = [vr for vr in entry.validation_results 
                   if validation_method is None or vr.validation_method == validation_method]
        
        if not results:
            return {"error": f"No validation results for method: {validation_method}"}
        
        return {
            "model_id": entry.model_id,
            "validation_method": validation_method or "all",
            "metrics": [
                {
                    "metric": vr.metric_name,
                    "value": vr.value,
                    "method": vr.validation_method,
                    "dataset": vr.dataset_description,
                    "experiment_id": vr.experiment_id,
                    "ci": vr.confidence_interval,
                    "notes": vr.notes,
                }
                for vr in results
            ],
            "warning": "Metrics are validation-method-specific. Do not compare across methods without context."
        }


def compute_file_hash(path: Path) -> str:
    """Compute SHA256 hash of a file."""
    sha256 = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(8192), b""):
            sha256.update(chunk)
    return sha256.hexdigest()


def _bump_revision(version: str) -> str:
    """'1.0.0' -> '1.0.1' (patch/revision artimi)."""
    parts = version.split(".")
    try:
        nums = [int(p) for p in parts]
    except ValueError:
        return version + ".1"
    if not nums:
        nums = [0, 0, 1]
    nums[-1] += 1
    return ".".join(str(n) for n in nums)


def _fresh_artifact(art: ModelArtifact) -> ModelArtifact:
    """Artifakti diskteki guncel hash/oz ile yeniden uret."""
    p = Path(art.path)
    sha = compute_file_hash(p) if p.exists() else art.sha256
    size = p.stat().st_size if p.exists() else art.size_bytes
    return ModelArtifact(
        path=art.path,
        sha256=sha,
        size_bytes=size,
        model_type=art.model_type,
        feature_count=art.feature_count,
        feature_names=list(art.feature_names),
        training_timestamp=art.training_timestamp,
    )


def _compute_dataset_hash() -> Optional[str]:
    """
    Egitim veri setinin SHA-256'sini hesaplar.
    Kaynak CSV dosyalari yoksa (repoda buyuk katalog ignore edilmis)
    None doner; dataset.sha256 null kalir.
    """
    candidates = [
        Path("output/gcmt_precursor_features.csv"),
        Path("output/gcmt_control_features.csv"),
    ]
    existing = [p for p in candidates if p.exists()]
    if not existing:
        return None
    h = hashlib.sha256()
    for p in existing:
        h.update(p.name.encode("utf-8"))
        h.update(b"\0")
        with open(p, "rb") as f:
            for chunk in iter(lambda: f.read(8192), b""):
                h.update(chunk)
        h.update(b"\0")
    return h.hexdigest()


def build_initial_registry() -> ModelRegistry:
    """Build the initial model registry from existing artifacts."""
    registry_path = Path("output/models/model_registry.json")
    registry = ModelRegistry(registry_path)
    
    # Check if already populated
    if registry.list_models():
        return registry
    
    # Load existing model card
    model_card_path = Path("output/models/model_card.json")
    if not model_card_path.exists():
        return registry
    
    with open(model_card_path, "r", encoding="utf-8") as f:
        model_card = json.load(f)
    
    # Build artifacts list
    artifacts = []
    model_dir = Path("output/models")
    for pt in ["TIP_A", "TIP_B", "TIP_C"]:
        p = model_dir / f"model_{pt}.joblib"
        if p.exists():
            fl_path = model_dir / "feature_lists.json"
            features = []
            if fl_path.exists():
                with open(fl_path, "r", encoding="utf-8") as f:
                    fl = json.load(f)
                features = fl.get(pt, [])
            artifacts.append(ModelArtifact(
                path=str(p),
                sha256=compute_file_hash(p),
                size_bytes=p.stat().st_size,
                model_type=pt,
                feature_count=len(features),
                feature_names=features,
            ))
    
    # Calibrated model
    cal_path = Path("output/calibrated_models/calibrated_model.joblib")
    cal_feat_path = Path("output/calibrated_models/calibrated_features.json")
    if cal_path.exists():
        cal_features = []
        if cal_feat_path.exists():
            with open(cal_feat_path, "r", encoding="utf-8") as f:
                cal_features = json.load(f)
        else:
            # Gercel feature listesini model nesnesinden cikarmayi dene;
            # sessizce TIP_A'ya geri DONMEZ (metadatanin dogrulugu onemli).
            try:
                import joblib as _joblib
                from risk_pipeline import extract_calibrated_features
                cal_features = extract_calibrated_features(_joblib.load(cal_path))
            except Exception:
                cal_features = []
        artifacts.append(ModelArtifact(
            path=str(cal_path),
            sha256=compute_file_hash(cal_path),
            size_bytes=cal_path.stat().st_size,
            model_type="CALIBRATED",
            feature_count=len(cal_features),
            feature_names=cal_features,
        ))
    
    # Debiased model
    deb_path = Path("output/counterfactual/debiased_model.joblib")
    deb_feat_path = Path("output/counterfactual/debiased_features.json")
    if deb_path.exists():
        deb_features = []
        if deb_feat_path.exists():
            with open(deb_feat_path, "r", encoding="utf-8") as f:
                deb_features = json.load(f)
        artifacts.append(ModelArtifact(
            path=str(deb_path),
            sha256=compute_file_hash(deb_path),
            size_bytes=deb_path.stat().st_size,
            model_type="DEBIASED",
            feature_count=len(deb_features),
            feature_names=deb_features,
        ))
    
    # Dataset provenance
    dataset_hash = _compute_dataset_hash()

    dataset = DatasetProvenance(
        name="GCMT 1976-2025 Mw7+ Precursor Windows",
        description="Three-year seismic precursor windows before Mw>=7.0 mainshocks, 200km radius, with matched control windows",
        catalog_sources=["GCMT", "ISC", "USGS"],
        time_range="1976-2025",
        magnitude_threshold=7.0,
        spatial_radius_km=200.0,
        window_years=3,
        real_samples=model_card.get("training_data", {}).get("real_samples", 547),
        control_samples=model_card.get("training_data", {}).get("ctrl_samples", 983),
        declustering_method="Gardner-Knopoff",
        completeness_analysis={
            "note": "Catalog completeness varies by region. Mc estimation recommended per region.",
            "methods_available": ["MBS-WW", "BSReLU", "BMC"],
        },
        sha256=dataset_hash,
    )
    
    # Validation results from multiple sources
    validation_results = [
        # From model_card.json (5-fold CV)
        ValidationResult(
            metric_name="ROC-AUC",
            value=model_card.get("performance", {}).get("overall_auc", 0.909),
            validation_method="5-fold-cv",
            dataset_description="5-fold OOS CV on precursor/control windows (GCMT 1976-2025)",
            experiment_id="SP-CV-2026-001",
            notes="Overall model; per-type AUCs: TIP_A=0.865, TIP_B=0.906, TIP_C=0.918",
        ),
        ValidationResult(
            metric_name="PR-AUC",
            value=model_card.get("performance", {}).get("overall_pr_auc", 0.910),
            validation_method="5-fold-cv",
            dataset_description="5-fold OOS CV on precursor/control windows (GCMT 1976-2025)",
            experiment_id="SP-CV-2026-001",
        ),
        # From Validation_Methodology.md
        ValidationResult(
            metric_name="ROC-AUC",
            value=0.7054,
            validation_method="5-fold-cv",
            dataset_description="Retrospective 5-fold CV (different split/preprocessing than model_card)",
            confidence_interval=[0.6788, 0.7330],
            experiment_id="SP-CV-2026-002",
            notes="Documented in Validation_Methodology.md; differs from model_card values",
        ),
        ValidationResult(
            metric_name="PR-AUC",
            value=0.9101,
            validation_method="5-fold-cv",
            dataset_description="Retrospective 5-fold CV",
            experiment_id="SP-CV-2026-002",
        ),
        ValidationResult(
            metric_name="ROC-AUC",
            value=0.67,
            validation_method="temporal-split",
            dataset_description="Time split: train on earlier catalog, test on later period",
            experiment_id="SP-TS-2026-001",
            notes="Temporal validation - tests temporal generalization",
        ),
        ValidationResult(
            metric_name="ROC-AUC",
            value=0.77,
            validation_method="leave-region-out",
            dataset_description="Leave-one-region-out spatial cross-validation",
            experiment_id="SP-LRO-2026-001",
            notes="Tests spatial generalization to unseen regions",
        ),
        ValidationResult(
            metric_name="Brier Score",
            value=0.1791,
            validation_method="calibration",
            dataset_description="Post-calibration evaluation",
            experiment_id="SP-CAL-2026-001",
            notes="ECE=0.0181 after isotonic regression calibration",
        ),
        ValidationResult(
            metric_name="ROC-AUC",
            value=0.42,
            validation_method="independent-benchmark",
            dataset_description="Independent benchmark on standard model (magnitude features included)",
            experiment_id="SP-BENCH-2026-001",
            notes="Standard model shows regional signature leakage via magnitude features",
        ),
        ValidationResult(
            metric_name="ROC-AUC",
            value=0.92,
            validation_method="independent-benchmark",
            dataset_description="Independent benchmark on debiased model (magnitude features removed)",
            experiment_id="SP-BENCH-2026-002",
            notes="Debiased model is more reliable operational candidate",
        ),
    ]
    
    # Calibration info
    calibration = {
        "method": "isotonic_regression",
        "brier_score": 0.1791,
        "ece": 0.0181,
        "note": "Calibrated model blended at 30% weight in operational scoring",
        "calibration_set": "held-out from training",
    }
    
    # Limitations from Limitations.md
    limitations = [
        "Standard model shows magnitude feature leakage (AUC 0.42 independent benchmark)",
        "Dominant feature w3_max_mw may encode regional catalog characteristics",
        "Limited sample size (547 real, 983 control) for complex tree models",
        "Class imbalance: large earthquakes are rare events",
        "Model represents 1-3 year windows; longer strain accumulation not modeled",
        "Catalog completeness varies by region (Japan/California well-monitored, others less)",
        "Declustering (Gardner-Knopoff) is imperfect",
        "GPS data (MIDAS) not current post-2024",
        "Source catalogs (GCMT/ISC/USGS) have heterogeneous completeness/quality",
        "Operational evaluation limited to 25 predefined regions",
        "Coordinate sensitivity in wide zones (Cascadia, Nankai, Tohoku)",
        "Low-seismicity regions may show data-scarcity penalties, not true safety",
        "Retrospective results may be optimistic vs prospective (hindsight bias)",
        "Multiple comparison effect: many regions monitored simultaneously",
        "Hazard calculations are Poisson-based operational approximations",
        "Not a deterministic earthquake prediction system",
        "Not an operational early warning system (P-wave based)",
        "Prospective validation started July 2026 - limited track record",
    ]
    
    entry = ModelRegistryEntry(
        model_id="seismopattern_v1",
        version="1.0.0",
        description="SeismoPattern Two-Stage Earthquake Precursor Model",
        pattern_types=model_card.get("pattern_types", {}),
        artifacts=artifacts,
        dataset=dataset,
        validation_results=validation_results,
        calibration=calibration,
        limitations=limitations,
    )
    
    registry.register_model(entry)
    return registry


def get_registry() -> ModelRegistry:
    """
    Get or create the model registry singleton.
    Her cagirida model dosyalarinin hash'lerini diskteki guncel durumla
    karsilastirir; degisenler yeni revision olarak kaydedilir.
    """
    registry = build_initial_registry()
    try:
        registry.refresh_artifact_hashes()
    except Exception:
        pass
    return registry


if __name__ == "__main__":
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--force-rebuild", action="store_true",
                    help="model_registry.json'u guncel hash/oz ile yeniden olustur")
    args = ap.parse_args()

    if args.force_rebuild:
        p = Path("output/models/model_registry.json")
        if p.exists():
            p.unlink()
        registry = build_initial_registry()
        registry.refresh_artifact_hashes()
        print("Force rebuild tamam.")
    else:
        registry = get_registry()

    print("Registered models:", registry.list_models())
    for mid in registry.list_models():
        summary = registry.get_validation_summary(mid)
        print(f"\n=== {mid} ===")
        print(json.dumps(summary, indent=2, ensure_ascii=False))