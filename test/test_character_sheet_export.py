"""Regression checks for nonuniform source rows and complete-pose extraction."""
import sys
import tempfile
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools/art'))
from export_playmates import magick, pose_bounds


class CharacterSheetExportTest(unittest.TestCase):
    def test_poses_cross_equal_grid_boundaries(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp) / 'sheet.png'
            boxes = [(x, y, 41, 61) for y in (5, 85, 170, 255) for x in (5, 105, 205)]
            draw = ' '.join(f'rectangle {x},{y} {x+w-1},{y+h-1}' for x,y,w,h in boxes)
            magick('-size', '300x360', 'xc:none', '-fill', 'white', '-draw', draw, source)
            self.assertEqual(pose_bounds(source), [f'{w}x{h}+{x}+{y}' for x,y,w,h in boxes])
            # The second row begins above the old y=90 crop, and the last above y=270.

    def test_incomplete_sheet_is_rejected(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp) / 'missing.png'
            magick('-size', '300x360', 'xc:none', '-fill', 'white', '-draw', 'rectangle 5,5 45,65', source)
            with self.assertRaisesRegex(ValueError, 'expected 12'):
                pose_bounds(source)


if __name__ == '__main__':
    unittest.main()
