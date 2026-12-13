"""Демонстрация правил классов предметной области без интерфейса, ИИ и СУБД."""

from dataclasses import dataclass
from datetime import datetime
from decimal import Decimal
from enum import Enum


class DraftState(Enum):
    NEW = 'photo_selected'
    IDENTIFYING = 'identifying'
    CONFIRMING = 'confirming'
    ANALYZING = 'analyzing'
    READY = 'ready'
    SAVING = 'saving'
    SAVED = 'saved'
    REJECTED = 'rejected'
    CANCELLED = 'cancelled'


class ConsultationStatus(Enum):
    PENDING = 'pending'
    COMPLETED = 'completed'
    FAILED = 'failed'


@dataclass(frozen=True)
class Estimate:
    values: dict[str, Decimal | None]
    advice: str


@dataclass
class MealDraft:
    ownerId: int
    requestId: int
    photo: str
    name: str | None = None
    massG: Decimal | None = None
    eatenAt: datetime | None = None
    mealType: str | None = None
    state: DraftState = DraftState.NEW
    portion: Estimate | None = None

    def begin_identification(self):
        if self.state is not DraftState.NEW:
            raise ValueError('Фото уже обрабатывается')
        self.state = DraftState.IDENTIFYING

    def set_identification(self, label: str | None):
        if self.state is not DraftState.IDENTIFYING:
            raise ValueError('Не ожидался результат распознавания')
        self.name = label.strip() if label else None
        self.state = DraftState.CONFIRMING if self.name else DraftState.REJECTED

    def confirm(self, name: str, mass: Decimal, time: datetime, type: str):
        if self.state is not DraftState.CONFIRMING:
            raise ValueError('Черновик не ожидает подтверждения')
        name = name.strip()
        if not name or len(name) > 200:
            raise ValueError('Укажите название блюда до 200 символов')
        if not mass.is_finite() or not Decimal('0.01') <= mass <= Decimal('999999.99'):
            raise ValueError('Масса должна быть от 0,01 до 999 999,99 г')
        if mass != mass.quantize(Decimal('0.01')):
            raise ValueError('Допустимо не более двух знаков после запятой')
        if time.tzinfo is None or type not in ('breakfast', 'lunch', 'dinner', 'snack'):
            raise ValueError('Укажите дату с часовым поясом и тип приёма')
        self.name, self.massG, self.eatenAt, self.mealType = name, mass, time, type
        self.state = DraftState.ANALYZING

    def applyEstimate(self, estimate: Estimate):
        if self.state is not DraftState.ANALYZING or self.massG is None:
            raise ValueError('Для расчёта подтвердите порцию')
        if not estimate.advice.strip():
            raise ValueError('Рекомендация отсутствует')
        for value in estimate.values.values():
            if value is not None and (not value.is_finite() or value < 0):
                raise ValueError('Некорректная оценка нутриента')
        values = {key: None if value is None else value * self.massG / Decimal(100)
                  for key, value in estimate.values.items()}
        self.portion = Estimate(values, estimate.advice.strip())
        self.state = DraftState.READY

    def analysis_failed(self):
        if self.state is not DraftState.ANALYZING:
            raise ValueError('Анализ не запущен')
        self.state = DraftState.CONFIRMING


@dataclass(frozen=True)
class SavedMeal:
    owner: int
    request: int
    name: str
    mass: Decimal
    portion: Estimate


class DemoDataGateway:
    """Упрощённое хранилище в памяти для демонстрации; реальная БД описана в схеме PostgreSQL."""

    def __init__(self):
        self.by_request: dict[int, SavedMeal] = {}

    def commitMeal(self, draft: MealDraft, owner: int) -> SavedMeal:
        if draft.ownerId != owner:
            raise PermissionError('Черновик принадлежит другому пользователю')
        existing = self.by_request.get(draft.requestId)
        if existing:
            if existing.owner != owner:
                raise PermissionError('Ключ принадлежит другому пользователю')
            draft.state = DraftState.SAVED
            return existing
        if draft.state is not DraftState.READY or not draft.name or draft.massG is None or draft.portion is None:
            raise ValueError('Черновик не готов к записи')
        draft.state = DraftState.SAVING
        result = SavedMeal(owner, draft.requestId, draft.name, draft.massG, draft.portion)
        self.by_request[draft.requestId] = result
        draft.state = DraftState.SAVED
        return result


@dataclass
class Consultation:
    status: ConsultationStatus = ConsultationStatus.PENDING
    answer: str | None = None

    def finish(self, answer: str):
        if self.status is not ConsultationStatus.PENDING or not answer.strip():
            raise ValueError('Ожидается непустой ответ на открытый вопрос')
        self.answer = answer.strip()
        self.status = ConsultationStatus.COMPLETED

    def fail(self):
        if self.status is not ConsultationStatus.PENDING:
            raise ValueError('Обращение уже завершено')
        self.status = ConsultationStatus.FAILED


