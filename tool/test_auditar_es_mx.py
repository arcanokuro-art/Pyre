import unittest

from auditar_es_mx import classify_candidate, english_candidate


class AuditoriaEsMxTest(unittest.TestCase):
    def test_detecta_textos_visibles(self):
        for value in ('Search Character', 'No chats yet', 'Chat Settings'):
            self.assertTrue(english_candidate(value), value)
        for value in ('Buscar personaje', 'Conversaciones', 'https://example.com'):
            self.assertFalse(english_candidate(value), value)

    def test_no_confunde_marcadores_con_texto_ingles(self):
        self.assertFalse(english_candidate('<<PYRE_ERR_DETAILS>>'))
        self.assertFalse(english_candidate('${nombre}'))

    def test_clasificacion_conservadora(self):
        self.assertEqual(classify_candidate({
            'archivo': 'lib/services/chat_prompt_builder.dart',
            'texto': 'You are the narrator',
        }), 'instrucción interna')
        self.assertEqual(classify_candidate({
            'archivo': 'lib/screens/example.dart',
            'texto': 'Search Character',
        }), 'revisar presentación')


if __name__ == '__main__':
    unittest.main()
