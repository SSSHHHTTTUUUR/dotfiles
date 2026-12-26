"""Run in a Wayland session with python3 -B tests/test_waybar_mixer.py."""
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "config/waybar"))
import mixer


class MixerTests(unittest.TestCase):
    @patch("mixer.playback", return_value=[])
    @patch("mixer.volume", return_value=(40, False))
    def test_popup_keeps_keyboard_with_active_app(self, volume, playback):
        popup = mixer.Mixer(None)
        self.addCleanup(popup.destroy)
        self.assertEqual(mixer.Layer.get_keyboard_mode(popup), mixer.Layer.KeyboardMode.NONE)
        with patch.object(popup, "close") as close:
            popup.emit("focus-out-event", mixer.Gdk.Event.new(mixer.Gdk.EventType.FOCUS_CHANGE))
            close.assert_not_called()

    @patch("mixer.wp")
    def test_only_playback_nodes(self, wp):
        wp.side_effect = [
            "Audio\n └─ Streams:\n        52. Player\n             65. FL > sink\n"
            "        54. Recorder\n\nVideo\n └─ Streams:\n        55. Camera\n",
            'media.class = "Stream/Output/Audio"\napplication.name = "Music"\nobject.serial = "99"',
            'media.class = "Stream/Input/Audio"',
        ]
        self.assertEqual(list(mixer.playback()), [(("52", "99"), "Music")])
        self.assertEqual(wp.call_count, 3)

    @patch("mixer.wp")
    def test_slider_targets_only_live_streams_of_one_app(self, wp):
        wp.side_effect = ["Volume: 0.41", "Volume: 0.32", 'object.serial = "99"',
                          "", 'object.serial = "101"']
        row = mixer.Channel("Music", [("52", "99"), ("53", "100")])
        self.assertEqual(wp.call_count, 2)
        row.scale.set_value(25)
        writes = [c.args for c in wp.call_args_list if c.args[0].startswith("set-")]
        self.assertEqual(writes, [("set-volume", "52", "25%")])


if __name__ == "__main__":
    unittest.main()
