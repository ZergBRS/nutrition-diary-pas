from model import MealDraft, Estimate, DemoDataGateway, Consultation, DraftState, ConsultationStatus
from decimal import Decimal as D
from datetime import datetime
import unittest

class Tests(unittest.TestCase):
    def setUp(self):
        self.d = MealDraft(101,901,'breakfast.jpg')
        self.d.begin_identification()
        self.d.set_identification('Рис')
        self.db = DemoDataGateway()

    def confirm(self,m='200'):
        self.d.confirm('Каша', D(m), datetime.fromisoformat('2026-11-05T08:30:00+03:00'), 'breakfast')

    def prepare(self):
        self.confirm()
        self.d.applyEstimate(Estimate(dict(kcal=D(113),protein=D(4),fat=D(3),carbs=D('17.5'),c=None,zero=D(0)),'Несладкий чай'))

    def test_portion(self):
        self.prepare()
        self.assertEqual(self.d.name,'Каша')
        self.assertEqual(self.d.portion.values, dict(kcal=226,protein=8,fat=6,carbs=35,c=None,zero=0))

    def test_mass(self):
        for m in ['0','-1','1.001','1000000','NaN']:
            with self.assertRaises(ValueError):
                self.confirm(m)
            self.assertEqual(self.d.state,DraftState.CONFIRMING)

    def test_limits(self):
        for m in ['0.01','999999.99']:
            self.confirm(m)
            self.assertEqual(self.d.state,DraftState.ANALYZING)
            self.d.analysis_failed()

    def test_early(self):
        with self.assertRaises(ValueError):
            self.db.commitMeal(self.d,101)
        self.assertFalse(self.db.by_request)

    def test_owner(self):
        self.prepare()
        with self.assertRaises(PermissionError):
            self.db.commitMeal(self.d,102)
        self.assertFalse(self.db.by_request)

    def test_repeat(self):
        self.prepare()
        first=self.db.commitMeal(self.d,101)
        self.assertIs(first,self.db.commitMeal(self.d,101))
        self.assertEqual(len(self.db.by_request),1)

    def test_ai(self):
        self.confirm()
        with self.assertRaises(ValueError):
            self.d.applyEstimate(Estimate({'fat':D(-1)},'Чай'))
        self.d.analysis_failed()
        self.assertEqual(self.d.state,DraftState.CONFIRMING)
        self.assertIsNone(self.d.portion)

    def test_chat(self):
        q=Consultation()
        q.finish('Запечь')
        self.assertEqual(q.status,ConsultationStatus.COMPLETED)
        with self.assertRaises(ValueError):
            q.finish('Второй ответ')
        r=Consultation()
        r.fail()
        self.assertEqual(r.status,ConsultationStatus.FAILED)
        self.assertIsNone(r.answer)

if __name__=='__main__':
    unittest.main(verbosity=2)
