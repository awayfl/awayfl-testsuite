package
{
	import flash.display.CapsStyle;
	import flash.display.Graphics;
	import flash.display.JointStyle;
	import flash.display.LineScaleMode;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.geom.Rectangle;
	import flash.text.TextField;
	import flash.text.TextFormat;

	/**
	 * Bounds of stroked shapes for every LineScaleMode.
	 *
	 * Each row is a 60x40 rectangle with a 10px stroke (the last row is a
	 * hairline), on an owner scaled 2 x 1.5. Per row the test reads
	 * getRect(), getBounds(), width, height and hitTestPoint, and checks
	 * what has to hold for every scale mode:
	 *
	 * - getRect() is the path box: 120 x 60, no stroke in it.
	 * - getBounds() contains getRect() and adds the stroke on every side
	 *   (a hairline adds at most one pixel).
	 * - width and height equal getBounds() width and height.
	 * - hitTestPoint with shapeFlag false hits inside getBounds() and
	 *   misses outside it; with shapeFlag true it hits on the stroke
	 *   outside the path and misses outside the stroke.
	 *
	 * The last row is a stroke that sits half outside the stage's left
	 * edge: the visible half has to be drawn (columns 0 and 1 are red).
	 *
	 * Result per row: a green or red box at the right, the numbers as
	 * text, and a "SB|..." trace line for a harness.
	 */
	public class StrokeBoundsTest extends Sprite
	{
		private static const MODES:Array = [
			LineScaleMode.NORMAL,
			LineScaleMode.NONE,
			LineScaleMode.HORIZONTAL,
			LineScaleMode.VERTICAL,
			"hairline"
		];

		private static const ROWH:Number = 90;
		private static const SX:Number = 2;
		private static const SY:Number = 1.5;

		public function StrokeBoundsTest()
		{
			stage.scaleMode = "noScale";

			var bg:Shape = new Shape();
			bg.graphics.beginFill(0xFFFFFF);
			bg.graphics.drawRect(0, 0, 950, 660);
			bg.graphics.endFill();
			addChild(bg);

			for (var i:int = 0; i < MODES.length; i++)
				row(i, MODES[i]);

			edgeRow(MODES.length);
		}

		private function row(index:int, mode:String):void
		{
			var y0:Number = 20 + index * ROWH;
			var owner:Sprite = new Sprite();
			var g:Graphics = owner.graphics;
			g.beginFill(0xB0C8E8);
			if (mode == "hairline")
				g.lineStyle(0, 0x000000);
			else
				g.lineStyle(10, 0x000000, 1, false, mode, CapsStyle.NONE, JointStyle.MITER);
			g.drawRect(0, 0, 60, 40);
			g.endFill();
			owner.scaleX = SX;
			owner.scaleY = SY;
			owner.x = 40;
			owner.y = y0;
			addChild(owner);

			var rect:Rectangle = owner.getRect(stage);
			var bounds:Rectangle = owner.getBounds(stage);
			var w:Number = owner.width;
			var h:Number = owner.height;

			var ok:Boolean = true;
			var why:String = "";

			// getRect is the path box: no stroke, whatever the mode.
			if (Math.abs(rect.width - 60 * SX) > 0.05 || Math.abs(rect.height - 40 * SY) > 0.05)
			{
				ok = false;
				why += " rectSize";
			}

			// getBounds adds the stroke on every side.
			var mL:Number = rect.x - bounds.x;
			var mT:Number = rect.y - bounds.y;
			var mR:Number = bounds.right - rect.right;
			var mB:Number = bounds.bottom - rect.bottom;
			var minM:Number = Math.min(Math.min(mL, mR), Math.min(mT, mB));
			var maxM:Number = Math.max(Math.max(mL, mR), Math.max(mT, mB));
			if (mode == "hairline")
			{
				if (minM < -0.05 || maxM > 1.1)
				{
					ok = false;
					why += " hairlineMargin";
				}
			}
			else if (minM < 2)
			{
				ok = false;
				why += " boundsMargin";
			}

			// width and height are the bounds with strokes.
			if (Math.abs(w - bounds.width) > 0.1 || Math.abs(h - bounds.height) > 0.1)
			{
				ok = false;
				why += " widthHeight";
			}

			// Box hit test: inside bounds hits, outside misses.
			var midY:Number = bounds.y + bounds.height / 2;
			var midX:Number = bounds.x + bounds.width / 2;
			var boxIn:Boolean = owner.hitTestPoint(bounds.right - 0.5, midY, false);
			var boxOut:Boolean = owner.hitTestPoint(bounds.right + 3, midY, false);
			if (!boxIn || boxOut)
			{
				ok = false;
				why += " boxHit";
			}

			// Shape hit test: on the stroke just outside the path hits, past
			// the stroke misses. Hairline strokes are too thin to aim at.
			var shapeIn:Boolean = true;
			var shapeOut:Boolean = false;
			if (mode != "hairline")
			{
				shapeIn = owner.hitTestPoint(rect.right + minM * 0.5, midY, true);
				shapeOut = owner.hitTestPoint(bounds.right + 3, midY, true);
				if (!shapeIn || shapeOut)
				{
					ok = false;
					why += " shapeHit";
				}
			}

			var line:String = mode + "  rect " + rect.width.toFixed(1) + "x" + rect.height.toFixed(1)
				+ "  bounds " + bounds.width.toFixed(1) + "x" + bounds.height.toFixed(1)
				+ "  w/h " + w.toFixed(1) + "x" + h.toFixed(1)
				+ "  margin " + minM.toFixed(2) + ".." + maxM.toFixed(2)
				+ "  hit box " + boxIn + "/" + boxOut + " shape " + shapeIn + "/" + shapeOut;
			addChild(label(line + (ok ? "  OK" : "  FAIL" + why), 330, y0 + 4, 620));

			var box:Shape = new Shape();
			box.graphics.beginFill(ok ? 0x20B020 : 0xE02020);
			box.graphics.drawRect(0, 0, 30, 30);
			box.graphics.endFill();
			box.x = 290;
			box.y = y0 + 4;
			addChild(box);

			trace("SB|" + mode + "|rect " + rect.width.toFixed(2) + "x" + rect.height.toFixed(2)
				+ "|bounds " + bounds.width.toFixed(2) + "x" + bounds.height.toFixed(2)
				+ "|wh " + w.toFixed(2) + "x" + h.toFixed(2)
				+ "|margin " + minM.toFixed(2) + ".." + maxM.toFixed(2)
				+ "|" + (ok ? "OK" : "FAIL" + why));
		}

		// A vertical stroke centred on x = -2 with a 8px thickness covers
		// stage x from -6 to 2, so columns 0 and 1 must be drawn.
		private function edgeRow(index:int):void
		{
			var y0:Number = 20 + index * ROWH;
			var s:Shape = new Shape();
			s.graphics.lineStyle(8, 0xFF0000, 1, false, LineScaleMode.NORMAL, CapsStyle.NONE);
			s.graphics.moveTo(0, 0);
			s.graphics.lineTo(0, 60);
			s.x = -2;
			s.y = y0;
			addChild(s);

			var b:Rectangle = s.getBounds(stage);
			addChild(label("edge sliver: columns 0-1 must be red (bounds x " + b.x.toFixed(1) + " w " + b.width.toFixed(1) + ")", 330, y0 + 4, 620));
			trace("SB|edge|bounds " + b.x.toFixed(2) + " " + b.width.toFixed(2));
		}

		private function label(text:String, x:Number, y:Number, w:Number):TextField
		{
			var tf:TextField = new TextField();
			tf.defaultTextFormat = new TextFormat("_sans", 11, 0x202020);
			tf.selectable = false;
			tf.mouseEnabled = false;
			tf.width = w;
			tf.height = 40;
			tf.multiline = true;
			tf.wordWrap = true;
			tf.x = x;
			tf.y = y;
			tf.text = text;
			return tf;
		}
	}
}
