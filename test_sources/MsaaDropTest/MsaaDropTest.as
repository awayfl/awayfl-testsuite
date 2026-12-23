package {
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.text.TextField;
	import flash.utils.ByteArray;
	import flash.geom.Rectangle;

	/**
	 * Tests BitmapData.draw() followed by setPixel32 / setPixels after texture upload
	 * on 400x400 MSAA-sized bitmaps.
	 */
	[SWF(width="1000", height="620", frameRate="24", backgroundColor="#FFFFFF")]
	public class MsaaDropTest extends Sprite {
		public var frame:int = 0;
		private var a:BitmapData, b:BitmapData, c:BitmapData, d:BitmapData;
		private var tf:TextField;

		public function MsaaDropTest() {
			a = new BitmapData(400, 400, true, 0xFFFFFFFF);
			b = new BitmapData(400, 400, true, 0xFFFFFFFF);
			c = new BitmapData(400, 400, true, 0xFFFFFFFF);
			var ba:Bitmap = new Bitmap(a); ba.x = 0; ba.scaleX = ba.scaleY = 0.8; addChild(ba);
			var bb:Bitmap = new Bitmap(b); bb.x = 330; bb.scaleX = bb.scaleY = 0.8; addChild(bb);
			var bc:Bitmap = new Bitmap(c); bc.x = 660; bc.scaleX = bc.scaleY = 0.8; addChild(bc);
			d = new BitmapData(400, 400, true, 0xFFFFFFFF);
			var g:ByteArray = new ByteArray();
			for (var j:int = 0; j < 400 * 400; j++) g.writeUnsignedInt(0xFF00FF00);
			g.position = 0;
			d.setPixels(d.rect, g);
			var bd:Bitmap = new Bitmap(d); bd.y = 360; bd.scaleX = bd.scaleY = 0.6; addChild(bd);
			tf = new TextField(); tf.x = 260; tf.y = 360; tf.wordWrap = true; tf.width = 700; tf.height = 200; addChild(tf);
			addEventListener(Event.ENTER_FRAME, onFrame);
		}

		private function hex(v:uint):String { return "0x" + v.toString(16).toUpperCase(); }

		private function onFrame(e:Event):void {
			frame++;
			if (frame == 2) {
				var s:Shape = new Shape();
				s.graphics.beginFill(0xFF0000); s.graphics.drawCircle(200, 200, 150); s.graphics.endFill();
				a.draw(s);
				d.draw(s);
				c.draw(s);
				b.fillRect(b.rect, 0xFF00FF00);
				trace("MSAA-PHASE drawn");
			}
			if (frame == 20) {
				for (var y:int = 20; y < 60; y++)
					for (var x:int = 20; x < 60; x++) {
						a.setPixel32(x, y, 0xFF0000FF);
						b.setPixel32(x, y, 0xFF0000FF);
						d.setPixel32(x, y, 0xFF0000FF);
					}
				var buf:ByteArray = new ByteArray();
				for (var i:int = 0; i < 40 * 40; i++) buf.writeUnsignedInt(0xFF0000FF);
				buf.position = 0;
				c.setPixels(new Rectangle(20, 20, 40, 40), buf);
				trace("MSAA-PHASE modified");
			}
			if (frame == 30) {
				var r:String = "MSAA-RESULT a.center=" + hex(a.getPixel32(200, 200)) + " a.block=" + hex(a.getPixel32(40, 40)) + " a.corner=" + hex(a.getPixel32(390, 390))
					+ " b.center=" + hex(b.getPixel32(200, 200)) + " b.block=" + hex(b.getPixel32(40, 40))
					+ " d.center=" + hex(d.getPixel32(200, 200)) + " d.block=" + hex(d.getPixel32(40, 40)) + " d.corner=" + hex(d.getPixel32(390, 390))
					+ " c.center=" + hex(c.getPixel32(200, 200)) + " c.block=" + hex(c.getPixel32(40, 40)) + " c.corner=" + hex(c.getPixel32(390, 390));
				trace(r);
				tf.text = r;
				removeEventListener(Event.ENTER_FRAME, onFrame);
			}
		}
	}
}
