package {
	import flash.display.Sprite;

	// checks display list order after addChild, addChildAt, swapChildren and removeChild
	[SWF(width="550", height="400", frameRate="24", backgroundColor="#FFFFFF")]
	public class ChildOrder extends Sprite {
		public function ChildOrder() {
			var a:Sprite = make("a", 0xE53935);
			var b:Sprite = make("b", 0x43A047);
			var c:Sprite = make("c", 0x1E88E5);
			addChild(a);
			addChild(b);
			trace("after addChild: " + order());
			addChildAt(c, 1);
			trace("after addChildAt(c, 1): " + order());
			swapChildren(a, b);
			trace("after swapChildren(a, b): " + order());
			trace("index of b: " + getChildIndex(b) + ", child at 0: " + getChildAt(0).name);
			removeChild(c);
			trace("after removeChild(c): " + order() + ", c.parent is null: " + (c.parent == null));
		}

		private function make(name:String, color:uint):Sprite {
			var s:Sprite = new Sprite();
			s.name = name;
			s.graphics.beginFill(color);
			s.graphics.drawRect(0, 0, 60, 60);
			s.graphics.endFill();
			return s;
		}

		private function order():String {
			var names:Array = [];
			for (var i:int = 0; i < numChildren; i++) {
				names.push(getChildAt(i).name);
			}
			return names.join(",");
		}
	}
}
