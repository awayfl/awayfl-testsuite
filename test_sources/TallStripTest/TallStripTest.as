package {
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filters.GlowFilter;

	// Same display list and 96-frame loop as write_swf.py, built in code.
	[SWF(width="550", height="400", frameRate="24", backgroundColor="#2266BB")]
	public class TallStripTest extends Sprite {
		private var target:Sprite;
		private var dx:Number;
		private var dy:Number;
		private var startX:Number;
		private var startY:Number;
		private var frame:int = 0;

		public function TallStripTest() {
			var strip:Sprite = new Sprite();
			for (var i:int = 0; i < 30; i++) {
				strip.graphics.beginFill(((i * 53) % 256) << 16 | ((i * 97) % 256) << 8 | ((i * 151) % 256));
				strip.graphics.drawRect(0, i * 50, 120, 50);
				strip.graphics.endFill();
			}
			strip.filters = [new GlowFilter(0xFFFFFF, 1, 20, 20, 2, 1)];
			strip.cacheAsBitmap = true;
			strip.x = 215;
			strip.y = -550;
			addChild(strip);
			target = strip;
			dx = 0; dy = 100;
			startX = target.x;
			startY = target.y;
			addEventListener(Event.ENTER_FRAME, onFrame);
		}

		private function onFrame(e:Event):void {
			frame = frame % 96 + 1;
			if (frame == 1) {
				target.x = startX;
				target.y = startY;
				target.alpha = 1;
			} else if (frame == 25) {
				target.x = startX + dx;
				target.y = startY + dy;
			} else if (frame == 73) {
				target.alpha = 0.99;
			} else if (frame == 74) {
				target.alpha = 1;
			}
		}
	}
}
