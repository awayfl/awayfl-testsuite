package
{
	import flash.display.BitmapData;
	import flash.display.GradientType;
	import flash.display.Graphics;
	import flash.display.LineScaleMode;
	import flash.display.MovieClip;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filters.DropShadowFilter;
	import flash.geom.Matrix;
	import flash.geom.Rectangle;
	import flash.text.TextField;
	import flash.text.TextFormat;

	/**
	 * Grid of labelled panels, each one scale9 owner with a different
	 * content or transform setup.
	 *
	 * Base art is 120x90 with the centre slice from (30,30) to (90,60).
	 * Fills: 3x3 coloured cells split on those slice lines, so corner,
	 * edge and centre regions are told apart by colour. Strokes: an outer
	 * rectangle and the four slice lines.
	 */
	public class Scale9CoverageTest extends Sprite
	{
		private static const PW:Number = 380;
		private static const PH:Number = 330;
		private static const CW:Number = 120;
		private static const CH:Number = 90;

		// 3x3 cell colours, row-major: corners warm, edges cool, centre grey.
		private static const CELL:Array = [
			0xE04040, 0x40A040, 0xE09020,
			0x9040C0, 0xB0B0B0, 0x4060D0,
			0xD040A0, 0x30B0B0, 0xD0C020
		];
		private static const XS:Array = [0, 30, 90, 120];
		private static const YS:Array = [0, 30, 60, 90];

		private var runtimeOwner:Sprite;
		private var frame:int = 0;

		public function Scale9CoverageTest()
		{
			stage.scaleMode = "noScale";
			var bg:Shape = new Shape();
			bg.graphics.beginFill(0xFFFFFF);
			bg.graphics.drawRect(0, 0, 1900, 1320);
			bg.graphics.endFill();
			addChild(bg);

			// Row 1: content types, uniform 2x scale.
			panel(0, 0, "1 fills only, scale 2x2", filled(), grid(), 2, 2);
			panel(1, 0, "2 strokes normal 4px, scale 2x2", stroked(LineScaleMode.NORMAL, 4), grid(), 2, 2);
			panel(2, 0, "3 strokes hairline, scale 2x2", stroked(LineScaleMode.NORMAL, 0), grid(), 2, 2);
			panel(3, 0, "4 strokes noHScale 4px, scale 2x1", stroked(LineScaleMode.HORIZONTAL, 4), grid(), 2, 1);
			panel(4, 0, "5 strokes noVScale 4px, scale 1x2", stroked(LineScaleMode.VERTICAL, 4), grid(), 1, 2);

			// Row 2: no-scale strokes, gradient, down scale, non-uniform, flip.
			panel(0, 1, "6 strokes noScale 4px, scale 2x2", stroked(LineScaleMode.NONE, 4), grid(), 2, 2);
			panel(1, 1, "7 linear gradient fill, scale 2x2", gradient(), grid(), 2, 2);
			panel(2, 1, "8 fills, scale 0.5x0.5", filled(), grid(), 0.5, 0.5);
			panel(3, 1, "9 fills+strokes, scale 2.2x1.2", filledAndStroked(), grid(), 2.2, 1.2);
			panel(4, 1, "10 fills, scale -2x2 (flip X)", filled(), grid(), -2, 2);

			// Row 3: rotation, nested children, large grid, degenerate grid.
			panel(0, 2, "11 fills, rotation 20, scale 2x2", filled(), grid(), 2, 2, 20);
			panel(1, 2, "12 nested counter-scaled child, 2x2", nestedCounter(), grid(), 2, 2);
			panel(2, 2, "13 nested Sprite child, scale 2x2", nestedSprite(), grid(), 2, 2);
			// Flash throws ArgumentError #2004 for both of these: the grid is
			// not strictly inside the object's geometry, or has a non-positive
			// size. Panel 14 catches it and applies a grid just inside the
			// shape so it stays 9-sliced. Panel 15 catches it and applies a
			// 1x1 grid.
			panel(3, 2, "14 grid larger than shape, near-bounds grid",
				smallShape(), new Rectangle(10, 10, 140, 100), 2, 2, 0,
				"throws2004", new Rectangle(21, 21, 58, 38));
			panel(4, 2, "15 degenerate 0x0, 1x1 clamp",
				filled(), new Rectangle(60, 45, 0, 0), 2, 2, 0,
				"throws2004", new Rectangle(60, 45, 1, 1));

			// Row 4: origin offset, mask, filter, runtime resize, bitmap fill last
			// because a bitmap fill can abort the rest of the frame.
			panel(0, 3, "16 shape origin offset (-40,-30), 2x2", offsetShape(), new Rectangle(20, 15, 30, 20), 2, 2, 0, "offset");
			panel(1, 3, "17 owner with mask, scale 2x2", filled(), grid(), 2, 2, 0, "mask");
			panel(2, 3, "18 owner with drop shadow, 2x2", filled(), grid(), 2, 2, 0, "filter");
			runtimeOwner = panel(3, 3, "19 runtime width/height x2 on frame 3", filled(), grid(), 1, 1);
			panel(4, 3, "20 bitmap fill, scale 2x2", bitmap(), grid(), 2, 2);

			addEventListener(Event.ENTER_FRAME, onFrame);
		}

		private function onFrame(e:Event):void
		{
			frame++;
			// Runtime resize after the first draws, through width/height.
			if (frame == 3) {
				runtimeOwner.width = CW * 2;
				runtimeOwner.height = CH * 2;
			}
		}

		private static function grid():Rectangle
		{
			return new Rectangle(30, 30, 60, 30);
		}

		private function panel(col:int, row:int, label:String, content:Sprite, g:Rectangle,
			sx:Number, sy:Number, rot:Number = 0, extra:String = null,
			fallbackGrid:Rectangle = null):Sprite
		{
			var ox:Number = col * PW;
			var oy:Number = row * PH;
			labelAt(ox + 8, oy + 2, label);

			// Cell frame to show the panel bounds.
			var frameShape:Shape = new Shape();
			frameShape.graphics.lineStyle(1, 0xCCCCCC);
			frameShape.graphics.drawRect(ox + 2, oy + 24, PW - 4, PH - 28);
			addChild(frameShape);

			var owner:Sprite = content;
			try {
				owner.scale9Grid = g;
			} catch (err:Error) {
				// #2004: grid not strictly inside the shape, or width/height <= 0.
				if (extra != "throws2004" || err.errorID != 2004)
					throw err;
				if (fallbackGrid)
					owner.scale9Grid = fallbackGrid;
			}
			owner.scaleX = sx;
			owner.scaleY = sy;
			if (rot != 0)
				owner.rotation = rot;

			// Place so the drawn art (which may start at negative coords or be
			// flipped) lands inside the cell.
			var px:Number = ox + 120;
			var py:Number = oy + 90;
			if (sx < 0)
				px = ox + 120 + CW * (-sx);
			if (extra == "offset") {
				px += 40 * sx;
				py += 30 * sy;
			}
			if (rot != 0) {
				px = ox + 130;
				py = oy + 90;
			}
			owner.x = px;
			owner.y = py;

			if (extra == "mask") {
				var m:Shape = new Shape();
				m.graphics.beginFill(0x000000);
				m.graphics.drawRect(px - 10, py + 20, CW * sx * 0.7, CH * sy);
				m.graphics.endFill();
				addChild(m);
				owner.mask = m;
			}
			if (extra == "filter")
				owner.filters = [new DropShadowFilter(6, 45, 0x000000, 1, 8, 8)];

			addChild(owner);
			return owner;
		}

		private function labelAt(x:Number, y:Number, text:String):void
		{
			var tf:TextField = new TextField();
			tf.defaultTextFormat = new TextFormat("_sans", 13, 0x000000, true);
			tf.autoSize = "left";
			tf.text = text;
			tf.x = x;
			tf.y = y;
			addChild(tf);
		}

		private static function drawCells(g:Graphics, dx:Number, dy:Number):void
		{
			for (var r:int = 0; r < 3; r++) {
				for (var c:int = 0; c < 3; c++) {
					g.beginFill(CELL[r * 3 + c]);
					g.drawRect(XS[c] + dx, YS[r] + dy, XS[c + 1] - XS[c], YS[r + 1] - YS[r]);
					g.endFill();
				}
			}
		}

		private static function filled():Sprite
		{
			var s:Sprite = new Sprite();
			drawCells(s.graphics, 0, 0);
			return s;
		}

		private static function stroked(mode:String, thickness:Number):Sprite
		{
			var s:Sprite = new Sprite();
			var g:Graphics = s.graphics;
			g.lineStyle(thickness, 0x102030, 1, false, mode);
			g.drawRect(0, 0, CW, CH);
			g.moveTo(30, 0); g.lineTo(30, CH);
			g.moveTo(90, 0); g.lineTo(90, CH);
			g.moveTo(0, 30); g.lineTo(CW, 30);
			g.moveTo(0, 60); g.lineTo(CW, 60);
			return s;
		}

		private static function filledAndStroked():Sprite
		{
			var s:Sprite = filled();
			var g:Graphics = s.graphics;
			g.lineStyle(4, 0x102030);
			g.drawRect(0, 0, CW, CH);
			return s;
		}

		private static function gradient():Sprite
		{
			var s:Sprite = new Sprite();
			var m:Matrix = new Matrix();
			m.createGradientBox(CW, CH, 0);
			s.graphics.beginGradientFill(GradientType.LINEAR, [0xFF3030, 0x3030FF], [1, 1], [0, 255], m);
			s.graphics.drawRect(0, 0, CW, CH);
			s.graphics.endFill();
			return s;
		}

		private static function bitmap():Sprite
		{
			var bd:BitmapData = new BitmapData(12, 12, false, 0xFFFFFF);
			for (var y:int = 0; y < 12; y++)
				for (var x:int = 0; x < 12; x++)
					bd.setPixel(x, y, ((x < 6) != (y < 6)) ? 0x202020 : 0xF0D040);
			var s:Sprite = new Sprite();
			s.graphics.beginBitmapFill(bd, null, true, false);
			s.graphics.drawRect(0, 0, CW, CH);
			s.graphics.endFill();
			return s;
		}

		// Background plus a child whose scale cancels the owner scale, like a
		// corner decoration kept at authored size. Child draws a marker at the
		// top-left corner and a line along the top to the centre slice.
		private static function nestedCounter():Sprite
		{
			var s:Sprite = filled();
			var deco:Sprite = new Sprite();
			deco.graphics.lineStyle(4, 0x000000);
			deco.graphics.moveTo(0, 0);
			deco.graphics.lineTo(30, 0);
			deco.graphics.moveTo(0, 0);
			deco.graphics.lineTo(0, 30);
			deco.graphics.beginFill(0x000000);
			deco.graphics.drawCircle(-8, -8, 6);
			deco.graphics.endFill();
			deco.scaleX = 0.5;
			deco.scaleY = 0.5;
			s.addChild(deco);
			return s;
		}

		private static function nestedSprite():Sprite
		{
			var s:Sprite = new Sprite();
			var inner:Sprite = new Sprite();
			drawCells(inner.graphics, 0, 0);
			s.addChild(inner);
			var mc:MovieClip = new MovieClip();
			mc.graphics.lineStyle(3, 0x000000);
			mc.graphics.drawRect(40, 35, 40, 20);
			s.addChild(mc);
			return s;
		}

		private static function smallShape():Sprite
		{
			var s:Sprite = new Sprite();
			s.graphics.beginFill(0x60C060);
			s.graphics.drawRect(20, 20, 60, 40);
			s.graphics.endFill();
			s.graphics.lineStyle(3, 0x102030);
			s.graphics.drawRect(20, 20, 60, 40);
			return s;
		}

		// Art drawn in negative coordinates, grid offset accordingly.
		private static function offsetShape():Sprite
		{
			var s:Sprite = new Sprite();
			drawCells(s.graphics, -40, -30);
			return s;
		}
	}
}
