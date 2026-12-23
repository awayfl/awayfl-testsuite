package
{
	import flash.display.LineScaleMode;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.text.TextField;
	import flash.text.TextFormat;

	/**
	 * Stroke thickness versus display-object scale, outside 9-slice.
	 *
	 * Columns: LineScaleMode NORMAL, NONE, HORIZONTAL, VERTICAL (4px),
	 * plus a hairline (thickness 0).
	 * Row A: parent scale 1x1
	 * Row B: parent scale 2x2
	 * Row C: parent scale 2x1
	 *
	 * Stage 950x660. No scale9Grid.
	 */
	public class StrokeScaleTest extends Sprite
	{
		private static const COLS:int = 5;
		private static const ROWS:int = 3;
		private static const PW:Number = 190;
		private static const PH:Number = 220;

		private static const MODES:Array = [
			LineScaleMode.NORMAL,
			LineScaleMode.NONE,
			LineScaleMode.HORIZONTAL,
			LineScaleMode.VERTICAL,
			"hairline"
		];
		private static const MODE_LABELS:Array = [
			"NORMAL 4px",
			"NONE 4px",
			"HORIZONTAL 4px",
			"VERTICAL 4px",
			"hairline"
		];
		private static const ROW_LABELS:Array = [
			"A  parent scale 1x1",
			"B  parent scale 2x2",
			"C  parent scale 2x1"
		];
		private static const ROW_SX:Array = [1, 2, 2];
		private static const ROW_SY:Array = [1, 2, 1];

		public function StrokeScaleTest()
		{
			stage.scaleMode = "noScale";
			var bg:Shape = new Shape();
			bg.graphics.beginFill(0xFFFFFF);
			bg.graphics.drawRect(0, 0, 950, 660);
			bg.graphics.endFill();
			addChild(bg);

			for (var r:int = 0; r < ROWS; r++) {
				for (var c:int = 0; c < COLS; c++) {
					cell(c, r);
				}
			}
		}

		private function cell(col:int, row:int):void
		{
			var ox:Number = col * PW;
			var oy:Number = row * PH;

			labelAt(ox + 6, oy + 4, ROW_LABELS[row] + "   " + MODE_LABELS[col]);

			var frame:Shape = new Shape();
			frame.graphics.lineStyle(1, 0xCCCCCC);
			frame.graphics.drawRect(ox + 2, oy + 22, PW - 4, PH - 26);
			addChild(frame);

			var parent:Sprite = new Sprite();
			var art:Sprite = strokeArt(MODES[col]);
			parent.addChild(art);
			parent.scaleX = ROW_SX[row];
			parent.scaleY = ROW_SY[row];

			// Art is a 40x40 cross of a horizontal and a vertical stroke,
			// centred on the parent's origin. Place the origin so the scaled
			// art sits in the middle of the cell.
			parent.x = ox + PW / 2;
			parent.y = oy + 28 + (PH - 28) / 2;
			addChild(parent);
		}

		private function strokeArt(mode:String):Sprite
		{
			var s:Sprite = new Sprite();
			var g:* = s.graphics;
			if (mode == "hairline")
				g.lineStyle(0, 0x102030);
			else
				g.lineStyle(4, 0x102030, 1, false, mode);

			// Horizontal stroke through the centre, and a vertical stroke.
			g.moveTo(-40, 0);
			g.lineTo(40, 0);
			g.moveTo(0, -40);
			g.lineTo(0, 40);
			return s;
		}

		private function labelAt(x:Number, y:Number, text:String):void
		{
			var tf:TextField = new TextField();
			tf.defaultTextFormat = new TextFormat("_sans", 11, 0x000000, true);
			tf.autoSize = "left";
			tf.text = text;
			tf.x = x;
			tf.y = y;
			addChild(tf);
		}
	}
}
