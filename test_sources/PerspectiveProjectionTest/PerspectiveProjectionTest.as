package {
	import flash.display.Sprite;
	import flash.geom.PerspectiveProjection;
	import flash.geom.Point;
	import flash.text.TextField;
	import flash.text.TextFormat;

	/**
	 * Tests PerspectiveProjection defaults, fieldOfView/focalLength/projectionCenter
	 * updates, toMatrix3D(), child/off-stage assignment, and null reset.
	 */
	[SWF(width="550", height="400", frameRate="24", backgroundColor="#FFFFFF")]
	public class PerspectiveProjectionTest extends GridTestBase {
		private var out:TextField;

		public function PerspectiveProjectionTest() {
			super();
		}

		override protected function setup():void {
			initGrid(1, 1, 550, 400, 0xFFFFFF);
			out = new TextField();
			out.defaultTextFormat = new TextFormat("_sans", 11);
			out.width = 550;
			out.height = 400;
			out.multiline = true;
			addChild(out);

			var r:Number = 1000;
			function f(n:Number):String { return String(Math.round(n * r) / r); }
			function pt(p:Point):String { return p ? "(" + f(p.x) + "," + f(p.y) + ")" : "null"; }
			function pp(p:PerspectiveProjection):String { return p ? "fov=" + f(p.fieldOfView) + " fl=" + f(p.focalLength) + " pc=" + pt(p.projectionCenter) : "null"; }
			function log(s:String):void { trace(s); out.text = out.text + s + "\n"; }

			var a:PerspectiveProjection = root.transform.perspectiveProjection;
			log("1 root: " + pp(a));
			log("2 same ref: " + (a == root.transform.perspectiveProjection));

			root.transform.perspectiveProjection.fieldOfView = 74.265168;
			root.transform.perspectiveProjection.projectionCenter = new Point(275, 200);
			log("3 root after set: " + pp(root.transform.perspectiveProjection));
			log("4 old ref: " + pp(a));

			var c:Sprite = new Sprite();
			addChild(c);
			log("5 child: " + pp(c.transform.perspectiveProjection));

			var n:PerspectiveProjection = new PerspectiveProjection();
			log("6 new: " + pp(n));
			n.focalLength = 1000;
			log("7 new fl=1000: " + pp(n));
			n.fieldOfView = 90;
			log("8 new fov=90: " + pp(n));

			c.transform.perspectiveProjection = n;
			var cp:PerspectiveProjection = c.transform.perspectiveProjection;
			log("9 child set: " + pp(cp) + " same=" + (cp == n));
			n.fieldOfView = 30;
			log("10 child after n change: " + pp(c.transform.perspectiveProjection));

			var p:Point = n.projectionCenter;
			p.x = 10;
			log("11 pc copy: " + pt(n.projectionCenter));

			var raw:Vector.<Number> = root.transform.perspectiveProjection.toMatrix3D().rawData;
			var m:Array = [];
			for (var i:int = 0; i < raw.length; i++) m.push(f(raw[i]));
			log("12 toMatrix3D: " + m.join(","));

			c.transform.perspectiveProjection = null;
			log("13 child null: " + pp(c.transform.perspectiveProjection));

			var off:Sprite = new Sprite();
			off.transform.perspectiveProjection = n;
			log("14 off-stage set: " + pp(off.transform.perspectiveProjection));
			addChild(off);
			log("15 off-stage then added: " + pp(off.transform.perspectiveProjection));

			root.transform.perspectiveProjection.focalLength = 400;
			log("16 root fl=400: " + pp(root.transform.perspectiveProjection));

			root.transform.perspectiveProjection = n;
			log("17 root set n: " + pp(root.transform.perspectiveProjection));

			root.transform.perspectiveProjection = null;
			log("18 root null: " + pp(root.transform.perspectiveProjection));
			finish();
		}
	}
}
