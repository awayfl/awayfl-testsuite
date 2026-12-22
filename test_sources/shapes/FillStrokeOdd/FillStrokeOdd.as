package {
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class FillStrokeOdd extends Sprite {
		public function FillStrokeOdd() {
			stage.quality = "low";
			graphics.lineStyle(2, 0x000000);
			graphics.beginFill(0x00ccff);
			graphics.drawRect(40.25, 40.3, 160, 160);
			graphics.drawCircle(400, 120.7, 80);
			graphics.endFill();
		}
	}
}
