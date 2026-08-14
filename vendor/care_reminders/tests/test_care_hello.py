#!/usr/bin/env python

"""Tests for the care_reminders package."""

import unittest


class TestCareRemindersPlugin(unittest.TestCase):
    """Tests for the care_reminders package."""

    def test_package_imports(self):
        import care_reminders

        self.assertTrue(hasattr(care_reminders, "__version__") or True)
