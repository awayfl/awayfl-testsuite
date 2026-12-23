package {
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.filters.GlowFilter;
	import flash.geom.Rectangle;
	import flash.text.TextField;
	import flash.text.TextFormat;

	// Image disposal cases. Every script BitmapData has a unique size
	// (100 + n) x (50 + n) for case n so a harness can find its image.
	// Click 1 runs the first release step, click 2 the second.
	[SWF(width="1600", height="900", frameRate="24", backgroundColor="#FFFFFF")]
	public class ImageDisposalTest extends Sprite {
		[Embed(source="tile.png")]
		private static const Tile:Class;

		private var _step:int = 0;
		private var _frame:int = 0;

		// case refs, released by the steps below
		private var bmp1:Bitmap;
		private var bmp2:Bitmap; private var bd2:BitmapData;
		private var shp3:Shape;
		private var shp4:Shape;
		private var shp5:Shape;
		private var shp6:Shape;
		private var bmp7:Bitmap; private var bd7:BitmapData;
		private var bmp8a:Bitmap; private var bmp8b:Bitmap; private var shp8:Shape; private var bd8:BitmapData;
		private var shp9:Shape; private var bd9:BitmapData;
		private var bmp10:Bitmap;
		private var bd11:BitmapData; private var bmp11dst:Bitmap;
		private var spr12:Sprite;
		private var spr13:Sprite;
		private var spr14:Sprite;
		private var spr15:Sprite;
		private var spr16:Sprite;
		private var emb17a:Bitmap; private var emb17b:Bitmap;
		private var bmp18:Bitmap;

		public function ImageDisposalTest() {
			// full-stage click target behind the cases
			var bg:Sprite = new Sprite();
			bg.graphics.beginFill(0xffffff);
			bg.graphics.drawRect(0, 0, 1600, 900);
			bg.graphics.endFill();
			addChild(bg);
			bg.addEventListener(MouseEvent.CLICK, onClick);
			addEventListener(Event.ENTER_FRAME, onAutoFrame);
			setup();
			trace("IDT ready");
		}

		private function cell(n:int, label:String, obj:DisplayObject):void {
			var col:int = (n - 1) % 6;
			var row:int = int((n - 1) / 6);
			obj.x = 20 + col * 265;
			obj.y = 40 + row * 290;
			addChild(obj);
			var t:TextField = new TextField();
			t.defaultTextFormat = new TextFormat("_sans", 12);
			t.width = 250;
			t.text = n + " " + label;
			t.x = obj.x;
			t.y = obj.y - 20;
			addChild(t);
		}

		private function bd(n:int, color:uint):BitmapData {
			var d:BitmapData = new BitmapData(100 + n, 50 + n, true, color);
			d.fillRect(new Rectangle(0, 0, 20, 20), 0xff000000);
			return d;
		}

		private function fillShape(d:BitmapData):Shape {
			var s:Shape = new Shape();
			s.graphics.beginBitmapFill(d);
			s.graphics.drawRect(0, 0, 200, 120);
			s.graphics.endFill();
			return s;
		}

		private function lineShape(d:BitmapData):Shape {
			var s:Shape = new Shape();
			s.graphics.lineStyle(12);
			s.graphics.lineBitmapStyle(d);
			s.graphics.drawRect(10, 10, 180, 100);
			return s;
		}

		private function vector(w:int, h:int, color:uint):Sprite {
			var s:Sprite = new Sprite();
			s.graphics.beginFill(color);
			s.graphics.drawRect(0, 0, w, h);
			s.graphics.endFill();
			s.graphics.beginFill(0x000000);
			s.graphics.drawCircle(w / 2, h / 2, 15);
			s.graphics.endFill();
			return s;
		}

		private function setup():void {
			bmp1 = new Bitmap(bd(1, 0xffff4444)); cell(1, "dropped by script", bmp1);
			bd2 = bd(2, 0xff44ff44); bmp2 = new Bitmap(bd2); cell(2, "dispose()", bmp2);
			shp3 = fillShape(bd(3, 0xff4444ff)); cell(3, "fill + clear()", shp3);
			shp4 = fillShape(bd(4, 0xffffaa00)); cell(4, "fill, shape removed", shp4);
			shp5 = lineShape(bd(5, 0xffaa00ff)); cell(5, "line bitmap + clear()", shp5);
			shp6 = lineShape(bd(6, 0xff00aaff)); cell(6, "line bitmap, shape removed", shp6);
			bd7 = bd(7, 0xff888888); bmp7 = new Bitmap(bd7); cell(7, "Bitmap removed, data kept", bmp7);
			bd8 = bd(8, 0xffff00aa);
			bmp8a = new Bitmap(bd8); cell(8, "shared: 2 Bitmaps + fill", bmp8a);
			bmp8b = new Bitmap(bd8); bmp8b.x = bmp8a.x + 120; bmp8b.y = bmp8a.y + 70; addChild(bmp8b);
			shp8 = fillShape(bd8); shp8.x = bmp8a.x; shp8.y = bmp8a.y + 140; shp8.scaleX = shp8.scaleY = 0.5; addChild(shp8);
			bd9 = bd(9, 0xff00ff88); shp9 = fillShape(bd9); cell(9, "fill in use, data dropped", shp9);
			var d10:BitmapData = bd(10, 0x00000000);
			d10.draw(vector(80, 40, 0x3366cc));
			bmp10 = new Bitmap(d10); cell(10, "draw() target", bmp10);
			bd11 = bd(11, 0xffcc6600);
			var dst:BitmapData = new BitmapData(90, 90, true, 0xffeeeeee);
			dst.draw(bd11);
			bmp11dst = new Bitmap(dst); cell(11, "draw() source dropped", bmp11dst);
			spr12 = vector(150, 80, 0xcc3333); spr12.cacheAsBitmap = true; cell(12, "cacheAsBitmap off", spr12);
			spr13 = vector(210, 80, 0x33cc33); spr13.cacheAsBitmap = true; cell(13, "cacheAsBitmap removed", spr13);
			spr14 = vector(150, 140, 0x3333cc); spr14.filters = [new GlowFilter(0x000000, 1, 8, 8, 2)]; cell(14, "filters off", spr14);
			spr15 = vector(210, 140, 0xcccc33); spr15.filters = [new GlowFilter(0x000000, 1, 8, 8, 2)]; cell(15, "filtered, removed", spr15);
			spr16 = vector(240, 110, 0x33cccc); spr16.cacheAsBitmap = true; cell(16, "cacheAsBitmap kept", spr16);
			emb17a = new Tile(); cell(17, "embedded x2, one removed", emb17a);
			emb17b = new Tile(); emb17b.x = emb17a.x + 125; emb17b.y = emb17a.y + 80; addChild(emb17b);
			bmp18 = new Bitmap(bd(18, 0xff666600)); cell(18, "Bitmap kept", bmp18);
		}

		private function drop(o:DisplayObject):void {
			removeChild(o);
		}

		private function onAutoFrame(e:Event):void {
			_frame++;
			if (_frame == 3 || _frame == 6) onClick(null);
			if (_frame >= 8) removeEventListener(Event.ENTER_FRAME, onAutoFrame);
		}

		private function onClick(e:MouseEvent):void {
			_step++;
			if (_step == 1) {
				trace("IDT step 1 begin");
				drop(bmp1); bmp1 = null;
				bd2.dispose(); drop(bmp2); bmp2 = null; bd2 = null;
				shp3.graphics.clear();
				drop(shp4); shp4 = null;
				shp5.graphics.clear();
				drop(shp6); shp6 = null;
				drop(bmp7); bmp7 = null;
				drop(bmp8a); bmp8a = null; shp8.graphics.clear(); bd8 = null;
				bd9 = null;
				drop(bmp10); bmp10 = null;
				bd11 = null;
				spr12.cacheAsBitmap = false;
				drop(spr13); spr13 = null;
				spr14.filters = [];
				drop(spr15); spr15 = null;
				drop(emb17a); emb17a = null;
				flushRemoved();
				trace("IDT step 1");
			} else if (_step == 2) {
				trace("IDT step 2 begin");
				drop(bmp8b); bmp8b = null;
				drop(emb17b); emb17b = null;
				flushRemoved();
				trace("IDT step 2");
			}
		}

		// the player reuses one event object per type and keeps its last target,
		// so remove a throwaway child last to keep that reference off the cases
		private function flushRemoved():void {
			var d:Sprite = new Sprite();
			addChild(d);
			removeChild(d);
		}
	}
}
