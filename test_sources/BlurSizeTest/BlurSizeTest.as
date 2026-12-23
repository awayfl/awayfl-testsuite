package {
import flash.display.*;
import flash.filters.*;
[SWF(width="800", height="600", backgroundColor="#808080", frameRate="30")]
public class BlurSizeTest extends Sprite {
	private var n:int = 0;
	private function box(bx:Number, by:Number, q:int):void {
		var col:int = n % 8, row:int = int(n / 8); n++;
		var h:Sprite = new Sprite(); h.x = col * 100; h.y = row * 80; addChild(h);
		h.graphics.beginFill(0x40C0E0); h.graphics.drawRect(10, 10, 60, 50); h.graphics.endFill();
		h.filters = [new BlurFilter(bx, by, q)];
	}
	public function BlurSizeTest() {
		var sizes:Array = [[0.5,0.5],[1,1],[1.5,1.5],[2,2],[2.5,2.5],[3,3],[4,4],[6,6],[2,0],[0,2],[2,6],[10,10]];
		for each (var q:int in [1, 3]) for each (var s:Array in sizes) box(s[0], s[1], q);
	}
}
}
