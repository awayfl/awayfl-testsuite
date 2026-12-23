package {
	import flash.display.Sprite;
	import flash.text.TextField;

	// draws a 4x3 grid of colored cells and traces each cell
	[SWF(width="550", height="400", frameRate="24", backgroundColor="#FFFFFF")]
	public class GridTrace extends Sprite {
		private var colors:Array = [0xE53935, 0xFB8C00, 0xFDD835, 0x43A047, 0x00ACC1, 0x1E88E5,
			0x3949AB, 0x8E24AA, 0xD81B60, 0x6D4C41, 0x757575, 0x212121];

		public function GridTrace() {
			var cols:int = 4, rows:int = 3, size:int = 80, gap:int = 10;
			for (var r:int = 0; r < rows; r++) {
				for (var c:int = 0; c < cols; c++) {
					var i:int = r * cols + c;
					var cell:Sprite = new Sprite();
					cell.graphics.lineStyle(2, 0x000000);
					cell.graphics.beginFill(colors[i]);
					cell.graphics.drawRect(0, 0, size, size);
					cell.graphics.endFill();
					cell.x = 20 + c * (size + gap);
					cell.y = 20 + r * (size + gap);
					addChild(cell);

					var label:TextField = new TextField();
					label.text = String(i);
					label.textColor = 0xFFFFFF;
					label.x = 4;
					label.y = 2;
					cell.addChild(label);

					trace("cell " + i + " row " + r + " col " + c + " color #" + colors[i].toString(16));
				}
			}
			trace("grid done: " + numChildren + " cells");
		}
	}
}
