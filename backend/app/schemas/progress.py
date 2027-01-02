from pydantic import BaseModel, ConfigDict, Field, model_validator
from app.services.learning_records import LearningEvent


def clean_snapshot(data: dict) -> dict:
    """Older clients can still submit these fields alongside valid progress."""
    retired = {"unlocked_towers", "tech_ranks", "has_stateful_inspection", "tower_level"}
    snapshot = {key: value for key, value in data.items() if key not in retired}
    student = snapshot.get("student")
    if isinstance(student, dict) and "tower_level" in student:
        snapshot["student"] = {key: value for key, value in student.items() if key != "tower_level"}
    return snapshot


class ProgressSyncRequest(BaseModel):
    """Godot `PlayerManager.get_save_data()` snapshot. Extra keys are stored, not rejected."""

    model_config = ConfigDict(extra="allow")

    learning_events: list[LearningEvent] = Field(default_factory=list, max_length=100)

    mock_max_stage_cleared: int = 1
    mastery_matrix: dict[str, float] = Field(default_factory=dict)
    locked_stages: dict = Field(default_factory=dict)
    completed_lessons: list[str] = Field(default_factory=list)
    credits: int = 0
    unlocked_skills: list[str] = Field(default_factory=list)
    lesson_progress: dict = Field(default_factory=dict)
    purchased_items: list[str] = Field(default_factory=list)

    @model_validator(mode="before")
    @classmethod
    def discard_retired_fields(cls, data: object) -> object:
        return clean_snapshot(data) if isinstance(data, dict) else data


class ProgressSyncResponse(BaseModel):
    ok: bool = True
    acknowledged_events: list[str] = Field(default_factory=list)
    story_paid: dict = Field(default_factory=dict)
    developer_unlocks: dict[str, dict] = Field(default_factory=dict)
