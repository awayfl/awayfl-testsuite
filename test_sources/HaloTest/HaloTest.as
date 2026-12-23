package {
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filters.GlowFilter;

	// Same display list and 96-frame loop as write_swf.py, built in code.
	[SWF(width="550", height="400", frameRate="24", backgroundColor="#2266BB")]
	public class HaloTest extends Sprite {
		private var target:Sprite;
		private var dx:Number;
		private var dy:Number;
		private var startX:Number;
		private var startY:Number;
		private var frame:int = 0;

		public function HaloTest() {
			var halo:Sprite = new Sprite();
			halo.graphics.beginFill(0xFF00FF);
			halo.graphics.drawRect(0, 0, 240, 40);
			halo.graphics.endFill();
			halo.filters = [new GlowFilter(0xFFFFFF, 1, 250, 250, 2, 1)];
			halo.x = 60;
			halo.y = 200;
			addChild(halo);
			target = halo;
			dx = 60; dy = 0;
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
