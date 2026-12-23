package
{
	import flash.display.Graphics;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.geom.Point;
	import flash.geom.Rectangle;
	import flash.text.TextField;
	import flash.text.TextFormat;

	/**
	 * Animated scale9 test. Every frame each panel changes one thing that
	 * decides how the owner is sliced, and a reference copy next to it is
	 * redrawn by hand with the same slicing maths, so a stale or wrong
	 * slice shows as a difference between the two.
	 *
	 * Stage 950x660, noScale, so one stage pixel is one view pixel.
	 * Base art is 60x45 with the centre slice from (15,15) to (45,30):
	 * 3x3 coloured cells split on those lines.
	 *
	 * Left of each cell: the scale9 owner. Right: the reference, drawn
	 * with plain rectangles mapped through the same slice maths.
	 * Top right of each cell: a status box (green = hit tests agree).
	 */
	public class Scale9MotionTest extends Sprite
	{
		private static const CELLW:Number = 316;
		private static const CELLH:Number = 330;
		private static const OFFX:Number = 10;
		private static const OFFY:Number = 60;
		private static const REFX:Number = 160;
		private static const AW:Number = 60;
		private static const AH:Number = 45;

		private static const XS:Array = [0, 15, 45, 60];
		private static const YS:Array = [0, 15, 30, 45];
		private static const CELL:Array = [
			0xE04040, 0x40A040, 0xE09020,
			0x9040C0, 0xB0B0B0, 0x4060D0,
			0xD040A0, 0x30B0B0, 0xD0C020
		];

		// Public so an external harness can read the state.
		public var frame:int = 0;

		private var panels:Array = [];

		public function Scale9MotionTest()
		{
			stage.scaleMode = "noScale";
			stage.frameRate = 24;

			var bg:Shape = new Shape();
			bg.graphics.beginFill(0xFFFFFF);
			bg.graphics.drawRect(0, 0, 950, 660);
			bg.graphics.endFill();
			addChild(bg);

			// 0 scale   1 width/height   2 grid   3 ancestor scale
			// 4 translation   5 scale + hairline stroke
			var titles:Array = [
				"1 scaleX/scaleY every frame",
				"2 width/height every frame",
				"3 scale9Grid every frame (fixed scale 2.4x2)",
				"4 ancestor scale every frame (owner fixed 2x)",
				"5 translation only (fixed scale 2.4x2)",
				"6 scale + hairline stroke + hit test"
			];
			for (var i:int = 0; i < 6; i++)
				panels.push(makePanel(i, titles[i]));

			addEventListener(Event.ENTER_FRAME, onFrame);
			onFrame(null);
		}

		private function makePanel(index:int, title:String):Object
		{
			var cx:Number = (index % 3) * CELLW;
			var cy:Number = int(index / 3) * CELLH;

			var cell:Shape = new Shape();
			cell.graphics.lineStyle(1, 0xC8C8C8);
			cell.graphics.drawRect(cx + 2, cy + 2, CELLW - 4, CELLH - 4);
			addChild(cell);

			addChild(label(title, cx + 8, cy + 6, CELLW - 40, 0x000000));

			var p:Object = {index: index, cx: cx, cy: cy};

			p.status = new Shape();
			p.status.x = cx + CELLW - 26;
			p.status.y = cy + 8;
			addChild(p.status);

			p.readout = label("", cx + 8, cy + 24, CELLW - 16, 0x303030);
			addChild(p.readout);
			p.hit = label("", cx + 8, cy + CELLH - 24, CELLW - 16, 0x303030);
			addChild(p.hit);

			// Ancestor for panel 4, plain holder otherwise.
			p.parentSprite = new Sprite();
			p.parentSprite.x = cx + OFFX;
			p.parentSprite.y = cy + OFFY;
			addChild(p.parentSprite);

			p.owner = new Sprite();
			drawArt(p.owner.graphics, index == 5);
			p.owner.scale9Grid = new Rectangle(15, 15, 30, 15);
			p.parentSprite.addChild(p.owner);

			p.refParent = new Sprite();
			p.refParent.x = cx + REFX;
			p.refParent.y = cy + OFFY;
			addChild(p.refParent);
			p.refShape = new Shape();
			p.refParent.addChild(p.refShape);

			return p;
		}

		private function drawArt(g:Graphics, stroke:Boolean):void
		{
			for (var r:int = 0; r < 3; r++)
			{
				for (var c:int = 0; c < 3; c++)
				{
					g.beginFill(CELL[r * 3 + c]);
					g.drawRect(XS[c], YS[r], XS[c + 1] - XS[c], YS[r + 1] - YS[r]);
					g.endFill();
				}
			}
			if (stroke)
			{
				// A hairline stroke around the art. The pick box padding for
				// a stroke depends on scale, so a stale box shows in the
				// hit test.
				g.lineStyle(0, 0x000000);
				g.drawRect(0, 0, AW, AH);
			}
		}

		// Map one coordinate through the 9-slice: the outer bands keep their
		// size, the centre band takes the rest.
		private function map(v:Number, lo:Number, size:Number, total:Number, scale:Number):Number
		{
			var mid:Number = total * scale - (total - size);
			var k:Number = mid / size;
			if (v <= lo)
				return v;
			if (v >= lo + size)
				return v + (k - 1) * size;
			return lo + (v - lo) * k;
		}

		private function drawRef(p:Object, gx:Number, gy:Number, gw:Number, gh:Number, sx:Number, sy:Number, stroke:Boolean):void
		{
			var g:Graphics = p.refShape.graphics;
			g.clear();
			for (var r:int = 0; r < 3; r++)
			{
				for (var c:int = 0; c < 3; c++)
				{
					var x0:Number = map(XS[c], gx, gw, AW, sx);
					var x1:Number = map(XS[c + 1], gx, gw, AW, sx);
					var y0:Number = map(YS[r], gy, gh, AH, sy);
					var y1:Number = map(YS[r + 1], gy, gh, AH, sy);
					g.beginFill(CELL[r * 3 + c]);
					g.drawRect(x0, y0, x1 - x0, y1 - y0);
					g.endFill();
				}
			}
			if (stroke)
			{
				g.lineStyle(0, 0x000000);
				g.drawRect(0, 0, AW * sx, AH * sy);
			}
		}

		private function onFrame(e:Event):void
		{
			frame++;
			var t:Number = frame * Math.PI / 60;

			for (var i:int = 0; i < panels.length; i++)
			{
				var p:Object = panels[i];
				var owner:Sprite = p.owner;
				var gx:Number = 15, gy:Number = 15, gw:Number = 30, gh:Number = 15;
				var sx:Number = 2, sy:Number = 2;
				var txt:String;

				// Reset what a previous frame may have set.
				owner.x = 0;
				owner.y = 0;
				p.parentSprite.scaleX = 1;
				p.parentSprite.scaleY = 1;
				p.refParent.scaleX = 1;
				p.refParent.scaleY = 1;
				p.refParent.x = p.cx + REFX;
				p.refParent.y = p.cy + OFFY;
				p.parentSprite.x = p.cx + OFFX;
				p.parentSprite.y = p.cy + OFFY;

				switch (i)
				{
					case 0:
					case 5:
						sx = 1.7 + 0.7 * Math.sin(t);
						sy = 1.7 + 0.7 * Math.sin(t * 1.3 + 1);
						owner.scaleX = sx;
						owner.scaleY = sy;
						txt = "scale " + sx.toFixed(2) + " x " + sy.toFixed(2);
						break;
					case 1:
						// Same maths through the width and height setters. A
						// scale9 owner's width/height setters change its scale.
						var w:Number = AW * (1.7 + 0.7 * Math.sin(t));
						var h:Number = AH * (1.7 + 0.7 * Math.sin(t * 1.3 + 1));
						owner.width = w;
						owner.height = h;
						sx = w / AW;
						sy = h / AH;
						txt = "width " + w.toFixed(1) + " height " + h.toFixed(1);
						break;
					case 2:
						sx = 2.4;
						sy = 2;
						gx = 9 + 6 * Math.sin(t);
						gy = 9 + 6 * Math.sin(t * 1.4 + 2);
						gw = 45 - 6 * Math.cos(t * 0.8) - gx;
						gh = 30 - 5 * Math.cos(t * 1.1) - gy;
						owner.scaleX = sx;
						owner.scaleY = sy;
						owner.scale9Grid = new Rectangle(gx, gy, gw, gh);
						txt = "grid " + gx.toFixed(1) + "," + gy.toFixed(1) + " " + gw.toFixed(1) + "x" + gh.toFixed(1);
						break;
					case 3:
						sx = 2;
						sy = 2;
						owner.scaleX = sx;
						owner.scaleY = sy;
						var ps:Number = 0.85 + 0.35 * Math.sin(t);
						p.parentSprite.scaleX = ps;
						p.parentSprite.scaleY = ps * 0.8;
						p.refParent.scaleX = ps;
						p.refParent.scaleY = ps * 0.8;
						txt = "ancestor " + ps.toFixed(2) + " x " + (ps * 0.8).toFixed(2);
						break;
					case 4:
						sx = 2.4;
						sy = 2;
						owner.scaleX = sx;
						owner.scaleY = sy;
						var dx:Number = 22 * Math.cos(t * 1.5);
						var dy:Number = 22 * Math.sin(t * 1.5);
						p.parentSprite.x = p.cx + OFFX + dx;
						p.parentSprite.y = p.cy + OFFY + dy;
						p.refParent.x = p.cx + REFX + dx;
						p.refParent.y = p.cy + OFFY + dy;
						txt = "offset " + dx.toFixed(1) + ", " + dy.toFixed(1);
						break;
				}

				drawRef(p, gx, gy, gw, gh, sx, sy, i == 5);
				p.readout.text = "f" + frame + "  " + txt;
				hitReadout(p, owner);
			}
		}

		// Points just inside and just outside the owner's right and bottom
		// edges, read after this frame's scale change.
		private function hitReadout(p:Object, owner:Sprite):void
		{
			var b:Rectangle = owner.getBounds(stage);
			var my:Number = b.y + b.height / 2;
			var mx:Number = b.x + b.width / 2;
			var inR:Boolean = owner.hitTestPoint(b.right - 3, my, true);
			var outR:Boolean = owner.hitTestPoint(b.right + 4, my, true);
			var inB:Boolean = owner.hitTestPoint(mx, b.bottom - 3, true);
			var outB:Boolean = owner.hitTestPoint(mx, b.bottom + 4, true);
			var ok:Boolean = inR && !outR && inB && !outB;

			var _hitLine:String = "hit R in:" + inR + " out:" + outR + "  B in:" + inB + " out:" + outB + (ok ? "  OK" : "  FAIL");
			p.hit.text = _hitLine;
			if (frame == 1 || frame == 5 || frame == 10) trace("S9M f=" + frame + " " + _hitLine);

			var g:Graphics = p.status.graphics;
			g.clear();
			g.beginFill(ok ? 0x20B020 : 0xE02020);
			g.drawRect(0, 0, 18, 18);
			g.endFill();
		}

		private function label(text:String, x:Number, y:Number, w:Number, color:uint):TextField
		{
			var tf:TextField = new TextField();
			tf.defaultTextFormat = new TextFormat("_sans", 11, color);
			tf.selectable = false;
			tf.mouseEnabled = false;
			tf.width = w;
			tf.height = 16;
			tf.x = x;
			tf.y = y;
			tf.text = text;
			return tf;
		}
	}
}
