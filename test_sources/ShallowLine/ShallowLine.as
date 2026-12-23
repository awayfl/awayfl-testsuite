package {
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class ShallowLine extends Sprite {
		public function ShallowLine() {
			stage.quality = "low";
			graphics.lineStyle(2, 0x000000);
			graphics.moveTo(40, 80);
			graphics.lineTo(480, 240.1469);
			graphics.moveTo(40, 260.5);
			graphics.lineTo(480, 338.0839);
			graphics.moveTo(40, 340);
			graphics.lineTo(500, 340);
			graphics.lineStyle(0, 0x000000);
			graphics.moveTo(40, 370);
			graphics.lineTo(500, 370);
		}
	}
}
