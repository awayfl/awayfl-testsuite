package {
	import flash.display.Sprite;
	import flash.display.StageQuality;
	import flash.geom.Matrix;
	import flash.geom.PerspectiveProjection;
	import flash.geom.Point;
	import flash.utils.getQualifiedClassName;

	/**
	 * Tests Transform.perspectiveProjection getter semantics:
	 * what an unset non-root object returns (before and after the root's projection is set),
	 * the root defaults, and whether modifying a projection returned by the getter
	 * changes the display object live or needs re-assigning through the setter.
	 * Panels (left to right), each a rotationY=50 child:
	 *  1 reference (child projection set, untouched)
	 *  2 child getter fieldOfView=120, not re-assigned
	 *  3 child getter fieldOfView=120, re-assigned through the setter
	 *  4 child getter projectionCenter moved, not re-assigned
	 *  5 reference inheriting the root projection
	 *  6 root getter fieldOfView=120, not re-assigned (child inherits root)
	 */
	[SWF(width="800", height="300", frameRate="24", backgroundColor="#FFFFFF")]
	public class PerspectiveProjectionGetterTest extends GridTestBase {
		private static const PANEL_W:int = 130;
		private static const PANEL_H:int = 300;

		public function PerspectiveProjectionGetterTest() {
			super();
		}

		override protected function setup():void {
			stage.quality = StageQuality.LOW;
			initGrid(1, 1, 800, 300, 0xFFFFFF);

			var r:Number = 1000;
			function f(n:Number):String { return String(Math.round(n * r) / r); }
			function pt(p:Point):String { return p ? "(" + f(p.x) + "," + f(p.y) + ")" : "null"; }
			function pp(p:PerspectiveProjection):String { return p ? "fov=" + f(p.fieldOfView) + " fl=" + f(p.focalLength) + " pc=" + pt(p.projectionCenter) : "null"; }

			// ---- (1) getter results for root and unset child ----
			var rootA:PerspectiveProjection = root.transform.perspectiveProjection;
			var rootB:PerspectiveProjection = root.transform.perspectiveProjection;
			trace("(1) root default: " + pp(rootA));
			trace("(1) root getter === root getter: " + (rootA === rootB));

			var child:Sprite = new Sprite();
			addChild(child);
			var childA:* = child.transform.perspectiveProjection;
			trace("(1) child unset, before root set: " + pp(childA) + " isNull=" + (childA == null) + " class=" + describeTypeName(childA));
			trace("(1) child unset === root getter: " + (childA === rootA));

			var rp:PerspectiveProjection = new PerspectiveProjection();
			rp.fieldOfView = 80;
			rp.projectionCenter = new Point(300, 120);
			root.transform.perspectiveProjection = rp;
			trace("(1) root after set fov=80 pc=(300,120): " + pp(root.transform.perspectiveProjection));
			var childB:* = child.transform.perspectiveProjection;
			trace("(1) child unset, after root set: " + pp(childB) + " isNull=" + (childB == null) + " class=" + describeTypeName(childB));
			trace("(1) child unset === root getter: " + (childB === root.transform.perspectiveProjection));

			var nested:Sprite = new Sprite();
			child.addChild(nested);
			trace("(1) nested grandchild unset: " + pp(nested.transform.perspectiveProjection));

			// ---- (2) root getter liveness ----
			var rg:PerspectiveProjection = root.transform.perspectiveProjection;
			rg.fieldOfView = 120;
			trace("(2) root getter fov=120, not re-assigned: reread root " + pp(root.transform.perspectiveProjection) + " getter now " + pp(rg));
			rg.projectionCenter = new Point(50, 60);
			trace("(2) root getter pc=(50,60), not re-assigned: reread root " + pp(root.transform.perspectiveProjection));
			rg.focalLength = 300;
			trace("(2) root getter fl=300, not re-assigned: reread root " + pp(root.transform.perspectiveProjection));

			// restore root to a known projection
			var rr:PerspectiveProjection = new PerspectiveProjection();
			rr.fieldOfView = 55;
			rr.projectionCenter = new Point(400, 150);
			root.transform.perspectiveProjection = rr;
			trace("(2) root reset: " + pp(root.transform.perspectiveProjection));
			var rg2:PerspectiveProjection = root.transform.perspectiveProjection;
			root.transform.perspectiveProjection = rg2;
			trace("(2) root getter re-assigned to itself: " + pp(root.transform.perspectiveProjection));

			// ---- (2) child getter liveness after the child has its own projection ----
			var cp0:PerspectiveProjection = new PerspectiveProjection();
			cp0.fieldOfView = 55;
			cp0.projectionCenter = new Point(65, 150);
			child.transform.perspectiveProjection = cp0;
			var cg:PerspectiveProjection = child.transform.perspectiveProjection;
			var cg2:PerspectiveProjection = child.transform.perspectiveProjection;
			trace("(2) child after set: " + pp(cg) + " child getter === child getter: " + (cg === cg2) + " child getter === assigned object: " + (cg === cp0));
			cg.fieldOfView = 120;
			trace("(2) child getter fov=120, not re-assigned: reread child " + pp(child.transform.perspectiveProjection) + " other getter " + pp(cg2));
			cg.projectionCenter = new Point(20, 30);
			trace("(2) child getter pc=(20,30), not re-assigned: reread child " + pp(child.transform.perspectiveProjection));
			child.transform.perspectiveProjection = cg;
			trace("(2) child getter re-assigned through setter: reread child " + pp(child.transform.perspectiveProjection));

			// assigning a fresh object, then changing the source object
			var src:PerspectiveProjection = new PerspectiveProjection();
			src.fieldOfView = 70;
			child.transform.perspectiveProjection = src;
			src.fieldOfView = 100;
			trace("(2) assigned object changed afterwards: reread child " + pp(child.transform.perspectiveProjection));

			// ---- comparison: matrix getter ----
			var m:Matrix = child.transform.matrix;
			trace("(cmp) matrix getter === matrix getter: " + (m === child.transform.matrix));
			m.tx = 123;
			trace("(cmp) matrix getter tx=123, not re-assigned: reread tx=" + child.transform.matrix.tx);

			// ---- visual panels ----
			drawPanels();
			finish();
		}

		private function describeTypeName(o:*):String {
			if (o == null) return "null";
			return getQualifiedClassName(o);
		}

		private function makePanel(index:int, color:uint):Sprite {
			var panel:Sprite = new Sprite();
			panel.x = index * PANEL_W;
			panel.graphics.lineStyle(1, 0x888888);
			panel.graphics.beginFill(0xF0F0F0);
			panel.graphics.drawRect(0, 0, PANEL_W, PANEL_H);
			panel.graphics.endFill();
			addChild(panel);

			var c:Sprite = new Sprite();
			c.graphics.beginFill(color);
			c.graphics.drawRect(-45, -60, 90, 120);
			c.graphics.endFill();
			c.graphics.beginFill(0x202020);
			c.graphics.drawRect(-45, -60, 15, 120);
			c.graphics.endFill();
			c.x = PANEL_W / 2;
			c.y = PANEL_H / 2;
			c.rotationY = 50;
			panel.addChild(c);
			return c;
		}

		private function ownProjection():PerspectiveProjection {
			var p:PerspectiveProjection = new PerspectiveProjection();
			p.fieldOfView = 55;
			p.projectionCenter = new Point(PANEL_W / 2, PANEL_H / 2);
			return p;
		}

		private function drawPanels():void {
			// 1 reference with own projection
			var c1:Sprite = makePanel(0, 0xD04040);
			c1.transform.perspectiveProjection = ownProjection();

			// 2 child getter fov=120, not re-assigned
			var c2:Sprite = makePanel(1, 0x40A040);
			c2.transform.perspectiveProjection = ownProjection();
			var g2:PerspectiveProjection = c2.transform.perspectiveProjection;
			g2.fieldOfView = 120;
			trace("(vis) panel2 child getter fov=120 not re-assigned: " + pp2(c2));

			// 3 child getter fov=120, re-assigned
			var c3:Sprite = makePanel(2, 0x4060D0);
			c3.transform.perspectiveProjection = ownProjection();
			var g3:PerspectiveProjection = c3.transform.perspectiveProjection;
			g3.fieldOfView = 120;
			c3.transform.perspectiveProjection = g3;
			trace("(vis) panel3 child getter fov=120 re-assigned: " + pp2(c3));

			// 4 child getter projectionCenter moved, not re-assigned
			var c4:Sprite = makePanel(3, 0xD0A020);
			c4.transform.perspectiveProjection = ownProjection();
			var g4:PerspectiveProjection = c4.transform.perspectiveProjection;
			g4.projectionCenter = new Point(PANEL_W / 2 + 40, PANEL_H / 2 - 60);
			trace("(vis) panel4 child getter pc moved not re-assigned: " + pp2(c4));

			// 5 reference with own projection equal to the root's (immune to root changes)
			var c5:Sprite = makePanel(4, 0xA040C0);
			var p5:PerspectiveProjection = new PerspectiveProjection();
			p5.fieldOfView = 55;
			p5.projectionCenter = new Point(4 * PANEL_W + PANEL_W / 2, PANEL_H / 2);
			c5.transform.perspectiveProjection = p5;

			// 6 root getter fov=120, not re-assigned; child inherits root
			makePanel(5, 0x20A0A0);
			var rootP:PerspectiveProjection = new PerspectiveProjection();
			rootP.fieldOfView = 55;
			rootP.projectionCenter = new Point(400, 150);
			root.transform.perspectiveProjection = rootP;
			var g6:PerspectiveProjection = root.transform.perspectiveProjection;
			g6.fieldOfView = 120;
			trace("(vis) panel6 root getter fov=120 not re-assigned: root " + pp2(root));
		}

		private function pp2(d:flash.display.DisplayObject):String {
			var p:PerspectiveProjection = d.transform.perspectiveProjection;
			if (!p) return "null";
			return "fov=" + Math.round(p.fieldOfView * 1000) / 1000 + " pc=(" + p.projectionCenter.x + "," + p.projectionCenter.y + ")";
		}
	}
}
