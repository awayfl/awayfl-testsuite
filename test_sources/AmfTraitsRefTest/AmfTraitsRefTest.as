package {
	import flash.display.Sprite;
	import flash.net.registerClassAlias;
	import flash.utils.ByteArray;

	/**
	 * Verifies AMF3 traits-reference serialization/deserialization when multiple
	 * instances of an aliased class are written into a ByteArray, plus object
	 * reference identity preservation.
	 */
	[SWF(width="600", height="360", frameRate="24", backgroundColor="#102A4C")]
	public class AmfTraitsRefTest extends GridTestBase {
		public function AmfTraitsRefTest() {
			super();
		}

		private function makeRoot():AmfTestRoot {
			var r:AmfTestRoot = new AmfTestRoot();
			r.label = "saved";
			for (var i:int = 0; i < 3; i++) {
				var it:AmfTestItem = new AmfTestItem();
				it.name = "item" + i;
				it.count = i * 10 + 1;
				r.items.push(it);
			}
			r.first = r.items[0];
			return r;
		}

		override protected function setup():void {
			initGrid(1, 1, 600, 360, 0x102A4C);
			registerClassAlias("AmfTestRoot", AmfTestRoot);
			registerClassAlias("AmfTestItem", AmfTestItem);

			var p:Sprite = addPanel(0, 0, "AMF3 Traits & Object Reference Round-Trip");
			var ba:ByteArray = new ByteArray();
			ba.writeObject(makeRoot());
			ba.position = 0;
			var out:* = ba.readObject();
			var r:AmfTestRoot = out as AmfTestRoot;

			check("root is AmfTestRoot", r != null, "got " + out);
			if (r != null) {
				checkEqual("root.label", r.label, "saved");
				checkEqual("root.items.length", r.items.length, 3);
				for (var i:int = 0; i < 3; i++) {
					var it:AmfTestItem = r.items[i] as AmfTestItem;
					check("item[" + i + "] is AmfTestItem", it != null);
					if (it != null) {
						checkEqual("item[" + i + "].name", it.name, "item" + i);
						checkEqual("item[" + i + "].count", it.count, i * 10 + 1);
					}
				}
				check("root.first === root.items[0]", r.first === r.items[0]);
			}

			labelAt(p, 16, 40, "Passed: " + checksPassed + "  Failed: " + checksFailed,
				checksFailed == 0 ? 0x88FF88 : 0xFF8888, 16);
			finish();
		}
	}
}

class AmfTestRoot {
	public var label:String = "";
	public var items:Array = [];
	public var first:AmfTestItem = null;
}

class AmfTestItem {
	public var name:String = "";
	public var count:int = 0;
}
