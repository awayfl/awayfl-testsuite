package {
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class FillStroke extends Sprite {
		public function FillStroke() {
			stage.quality = "low";
			graphics.lineStyle(2, 0x000000);
			graphics.beginFill(0x00ccff);
			graphics.drawRect(40, 40, 160, 160);
			graphics.drawCircle(400, 120, 80);
			graphics.endFill();
		}
	}
}
