package {
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class StrokeOnly extends Sprite {
		public function StrokeOnly() {
			stage.quality = "low";
			graphics.lineStyle(2, 0x000000);
			graphics.drawRect(40, 40, 160, 160);
			graphics.drawCircle(400, 120, 80);
			graphics.moveTo(120, 230);
			graphics.lineTo(170, 360);
			graphics.lineTo(70, 360);
			graphics.lineTo(120, 230);
		}
	}
}
