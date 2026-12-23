package {
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.geom.Matrix;
	import flash.geom.Point;
	import flash.geom.Rectangle;
	import flash.text.TextField;

	// Flip Dojo GPU churn (awaystudios/coolmath-conversions#221).
	// GameWorld.render() ran this.trash = new Image(FP.buffer) every frame: FlashPunk's Image
	// allocates a new 480x480 BitmapData and copyPixels the screen buffer into it, which is then
	// drawn rotated for the stage-flip. AwayFL creates a WebGL texture and framebuffer for each
	// new BitmapData. The old ones are GC-eligible, but JS GC rarely runs while the heap is small,
	// so live 480x480 textures/FBOs climb about 1 per frame until GC runs (level 3 reached ~1,445).
	// This test repeats that pattern for 120 frames. Compare the churn phase with the reuse phase,
	// which copies into one BitmapData like the fixed GameWorld.
	[SWF(width="480", height="480", frameRate="60", backgroundColor="#202020")]
	public class BitmapDataPerFrameChurn extends Sprite {
		private static const SIZE:int = 480;
		private static const FRAMES:int = 120;

		private var source:BitmapData;
		private var current:BitmapData;
		private var view:Bitmap;
		private var reused:BitmapData;
		private var screen:BitmapData;
		private var screenView:Bitmap;
		private var label:TextField;
		private var zero:Point = new Point(0, 0);
		private var frame:int = 0;
		private var phase:String = "churn";

		public function BitmapDataPerFrameChurn() {
			source = new BitmapData(SIZE, SIZE, false, 0xff202020);
			screen = new BitmapData(SIZE, SIZE, true, 0xff202020);
			screenView = new Bitmap(screen);
			addChild(screenView);
			view = new Bitmap();
			label = new TextField();
			label.textColor = 0xFFFFFF;
			label.width = 300;
			label.x = 8;
			label.y = 8;
			addChild(label);
			trace("start: 480x480 source, " + FRAMES + " churn frames + " + FRAMES + " reuse frames");
			addEventListener(Event.ENTER_FRAME, onFrame);
		}

		// coloured grid plus a marker that moves every frame
		private function drawSource(f:int):void {
			var colors:Array = [0xFFE53935, 0xFF43A047, 0xFF1E88E5, 0xFFFDD835];
			for (var r:int = 0; r < 8; r++) {
				for (var c:int = 0; c < 8; c++) {
					source.fillRect(new Rectangle(c * 60, r * 60, 58, 58), colors[(r + c) % 4]);
				}
			}
			var a:Number = f * Math.PI / 30;
			var mx:int = 240 + int(Math.cos(a) * 160) - 20;
			var my:int = 240 + int(Math.sin(a) * 160) - 20;
			source.fillRect(new Rectangle(mx, my, 40, 40), 0xFFFFFFFF);
		}

		private function onFrame(e:Event):void {
			frame++;
			drawSource(frame);
			var next:BitmapData;
			if (phase == "churn") {
				// like new Image(FP.buffer): new BitmapData + copyPixels, previous one dropped
				next = new BitmapData(SIZE, SIZE, true, 0);
				next.copyPixels(source, source.rect, zero);
			} else {
				// like the fixed GameWorld: one BitmapData reused every frame
				if (reused == null) {
					reused = new BitmapData(SIZE, SIZE, true, 0);
				}
				reused.copyPixels(source, source.rect, zero);
				next = reused;
			}
			view.bitmapData = next;
			current = next;

			// like trash.render: draw the snapshot rotated into the screen buffer
			var m:Matrix = new Matrix();
			m.translate(-SIZE / 2, -SIZE / 2);
			m.rotate(frame * Math.PI / 180);
			m.translate(SIZE / 2, SIZE / 2);
			screen.fillRect(screen.rect, 0xFF202020);
			screen.draw(view, m);
			label.text = phase + " frame " + frame;

			if (frame == 1 || frame == 30 || frame == 60 || frame == 90 || frame == FRAMES) {
				trace(phase + " frame " + frame + ": 480x480 BitmapData " + (phase == "churn" ? "allocated" : "reused") + " + copyPixels");
			}
			if (frame >= FRAMES) {
				trace(phase + " done: " + FRAMES + " frames");
				if (phase == "churn") {
					phase = "reuse";
					frame = 0;
				} else {
					removeEventListener(Event.ENTER_FRAME, onFrame);
					trace("BitmapDataPerFrameChurn done");
				}
			}
		}
	}
}
