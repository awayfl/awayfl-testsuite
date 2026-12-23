package {
import flash.display.*;
import flash.events.*;
import flash.filters.*;
import flash.geom.*;
[SWF(width="800", height="600", backgroundColor="#808080", frameRate="30")]
public class ColorTransformTest extends Sprite {
	private var n:int = 0;
	private var later:Array = [];
	private var CM:ColorMatrixFilter = new ColorMatrixFilter([1,0,0,0,0, 0,1,0,0,0, 0,0,1,0,0, 0,0,0,1,0]);
	private function ct(rm:Number, gm:Number, bm:Number, am:Number, ro:Number = 0, go:Number = 0, bo:Number = 0, ao:Number = 0):ColorTransform {
		return new ColorTransform(rm, gm, bm, am, ro, go, bo, ao);
	}
	private function rect(c:uint, a:Number = 1):Shape {
		var s:Shape = new Shape(); s.graphics.beginFill(c, a); s.graphics.drawRect(5, 5, 60, 50); s.graphics.endFill(); return s;
	}
	// holder cell; returns [holder]
	private function cell():Sprite {
		var col:int = n % 10, row:int = int(n / 10); n++;
		var h:Sprite = new Sprite(); h.x = col * 80; h.y = row * 75; addChild(h);
		h.addChild(rect(0xC8A050));
		return h;
	}
	private function sp(p:DisplayObjectContainer, t:ColorTransform = null):Sprite {
		var s:Sprite = new Sprite(); if (t) s.transform.colorTransform = t; p.addChild(s); return s;
	}
	public function ColorTransformTest() {
		var h:Sprite, a:Sprite, b:Sprite, c:Sprite, m:Shape;
		// row 0: basic
		h = cell();                                                        // 0 default
		h = cell(); h.transform.colorTransform = ct(1,1,1,1);               // 1 explicit identity
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1);             // 2 child multiplier
		h = cell(); h.transform.colorTransform = ct(1,1,1,1,60,-40,30);     // 3 child offsets
		h = cell(); h.alpha = 0.5;                                          // 4 alpha only
		h = cell(); a = sp(h, ct(0.5,0.8,1,1)); a.addChild(rect(0x40C0E0));  // 5 parent multiplier, child default
		h = cell(); a = sp(h, ct(1,1,1,1,50,0,0)); b = sp(a, ct(1,1,1,1,0,50,0)); b.addChild(rect(0x40C0E0)); // 6 nested offsets
		h = cell(); a = sp(h, ct(0.5,1,1,0.5)); b = sp(a, ct(1,0.5,1,0.5, 20,0,0)); b.addChild(rect(0x40C0E0)); // 7 nested mult + alpha
		h = cell(); a = sp(h, ct(0.5,1,1,1)); b = sp(a, ct(1,1,1,1)); c = sp(b, ct(1,1,1,0.5)); c.addChild(rect(0x40C0E0)); // 8 three levels, identity middle
		h = cell(); a = sp(h, ct(1.5,1,1,1,100,0,0)); b = sp(a, ct(1,1,1,1,-50,0,0)); b.addChild(rect(0x40C0E0)); // 9 clamp then offset
		// row 1: cacheAsBitmap
		h = cell(); h.cacheAsBitmap = true; h.transform.colorTransform = ct(0.5,1,1,1,0,30,0);   // 10 cached self ct
		h = cell(); h.cacheAsBitmap = true; a = sp(h, ct(0.5,1,1,1)); a.addChild(rect(0x40C0E0)); // 11 cached parent ct, child
		h = cell(); a = sp(h); a.cacheAsBitmap = true; a.transform.colorTransform = ct(0.5,1,0.5,1); a.addChild(rect(0x40C0E0)); // 12 cached child ct
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.cacheAsBitmap = true; a.addChild(rect(0x40C0E0)); // 13 parent ct, cached child
		h = cell(); h.transform.colorTransform = ct(1,0.5,1,1,0,0,40); a = sp(h); a.cacheAsBitmap = true; a.transform.colorTransform = ct(0.5,1,1,1); a.addChild(rect(0x40C0E0)); // 14 parent ct, cached child ct
		h = cell(); a = sp(h); a.cacheAsBitmap = true; b = sp(a); b.cacheAsBitmap = true; b.transform.colorTransform = ct(0.5,0.5,1,1); b.addChild(rect(0x40C0E0)); a.transform.colorTransform = ct(1,1,0.5,1); // 15 nested caches
		h = cell(); h.cacheAsBitmap = true; h.alpha = 0.5; a = sp(h); a.alpha = 0.5; a.addChild(rect(0x40C0E0)); // 16 cached alpha
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.addChild(rect(0x40C0E0)); a.cacheAsBitmap = true; b = sp(a, ct(1,0.5,1,1)); b.addChild(rect(0xE040C0, 0.5)); // 17 cached child with ct child
		h = cell(); a = sp(h, ct(0.6,1,1,1)); b = sp(a); b.addChild(rect(0x40C0E0)); b.cacheAsBitmap = true; // 18 uncached parent ct, cached grandchild
		h = cell(); h.cacheAsBitmap = true; h.transform.colorTransform = ct(1,1,1,1,-80,0,0); a = sp(h, ct(1,1,1,1,40,40,0)); a.addChild(rect(0x40C0E0)); // 19 cached parent offset
		// row 2: filters
		h = cell(); h.filters = [CM]; h.transform.colorTransform = ct(0.5,1,1,1,0,30,0);  // 20 filtered self ct
		h = cell(); h.filters = [CM]; a = sp(h, ct(0.5,1,1,1)); a.addChild(rect(0x40C0E0)); h.transform.colorTransform = ct(1,0.5,1,0.8); // 21 filtered parent ct, child ct
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.filters = [CM]; a.transform.colorTransform = ct(1,1,0.5,1); a.addChild(rect(0x40C0E0)); // 22 parent ct, filtered child ct
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.filters = [CM]; a.addChild(rect(0x40C0E0)); // 23 parent ct, filtered child
		h = cell(); h.filters = [new BlurFilter(2,2,1)]; h.transform.colorTransform = ct(0.5,0.5,1,1); a = sp(h, ct(1,1,1,1,0,0,60)); a.addChild(rect(0x40C0E0)); // 24 blur parent ct
		h = cell(); h.cacheAsBitmap = true; h.filters = [CM]; h.transform.colorTransform = ct(0.5,1,1,0.5); a = sp(h); a.addChild(rect(0x40C0E0)); // 25 cached + filtered parent ct
		h = cell(); a = sp(h); a.filters = [CM]; b = sp(a); b.filters = [CM]; b.transform.colorTransform = ct(0.5,1,1,1); a.transform.colorTransform = ct(1,0.5,1,1); b.addChild(rect(0x40C0E0)); // 26 nested filters
		h = cell(); h.filters = [CM]; h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.cacheAsBitmap = true; a.addChild(rect(0x40C0E0)); // 27 filtered parent ct, cached child
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.filters = [CM]; b = sp(a, ct(1,1,0.5,1)); b.addChild(rect(0x40C0E0)); // 28 parent ct, filtered middle, child ct
		h = cell(); h.filters = [new ColorMatrixFilter([0.3,0.3,0.3,0,0, 0.3,0.3,0.3,0,0, 0.3,0.3,0.3,0,0, 0,0,0,1,0])]; h.transform.colorTransform = ct(1,0.5,0.5,1,40,0,0); // 29 grayscale filter then ct
		// row 3: masks, scrollRect, LAYER
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); m = rect(0, 1); h.addChild(m); h.mask = m;   // 30 masked self ct
		h = cell(); a = sp(h, ct(0.5,1,1,0.5)); a.addChild(rect(0x40C0E0)); m = rect(0, 1); m.x = 10; h.addChild(m); a.mask = m; // 31 child masked, child ct, parent uncached
		h = cell(); h.cacheAsBitmap = true; h.transform.colorTransform = ct(0.5,1,1,1); m = rect(0, 1); m.x = 10; h.addChild(m); h.mask = m; // 32 cached + masked
		h = cell(); h.scrollRect = new Rectangle(0, 0, 50, 40); h.transform.colorTransform = ct(0.5,1,1,1,0,0,50); // 33 scrollRect self ct
		h = cell(); a = sp(h); a.scrollRect = new Rectangle(0, 0, 50, 40); h.transform.colorTransform = ct(0.5,1,1,1); a.addChild(rect(0x40C0E0)); // 34 parent ct, scrollRect child
		h = cell(); a = sp(h); a.scrollRect = new Rectangle(5, 5, 50, 40); a.transform.colorTransform = ct(1,0.5,1,1); a.addChild(rect(0x40C0E0)); // 35 scrollRect child ct
		h = cell(); h.blendMode = BlendMode.LAYER; h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.alpha = 0.5; a.addChild(rect(0x40C0E0)); // 36 LAYER parent ct
		h = cell(); h.blendMode = BlendMode.LAYER; a = sp(h, ct(0.5,1,1,0.5)); a.addChild(rect(0x40C0E0)); h.transform.colorTransform = ct(1,1,0.5,1); // 37 LAYER parent ct, child ct
		h = cell(); a = sp(h); a.blendMode = BlendMode.LAYER; a.filters = [CM]; a.transform.colorTransform = ct(0.5,1,1,1); h.transform.colorTransform = ct(1,0.5,1,1); a.addChild(rect(0x40C0E0)); // 38 LAYER filtered child
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.addChild(rect(0x40C0E0, 0.5)); b = sp(h); b.addChild(rect(0x40E040, 0.5)); b.x = 15; // 39 overlapping alpha children
		// row 4: changes after first frame
		h = cell(); later.push([h, "ct"]);                                              // 40 self ct set later
		h = cell(); a = sp(h); a.addChild(rect(0x40C0E0)); later.push([h, "ct", a]);      // 41 parent ct set later
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.addChild(rect(0x40C0E0)); later.push([h, "clearct"]); // 42 parent ct reset later
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.addChild(rect(0x40C0E0)); later.push([h, "filters"]); // 43 filters set later on parent with ct
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); h.filters = [CM]; a = sp(h); a.addChild(rect(0x40C0E0)); later.push([h, "unfilters"]); // 44 filters cleared later
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.addChild(rect(0x40C0E0)); later.push([h, "cache"]); // 45 cacheAsBitmap set later
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); h.cacheAsBitmap = true; a = sp(h); a.addChild(rect(0x40C0E0)); later.push([h, "uncache"]); // 46 cacheAsBitmap cleared later
		h = cell(); a = sp(h, ct(0.5,1,1,1)); b = sp(h, ct(1,1,0.5,1)); c = sp(a); c.addChild(rect(0x40C0E0)); later.push([b, "reparent", c]); // 47 reparent child to other ct parent
		h = cell(); a = sp(h, ct(0.5,1,1,1)); a.filters = [CM]; b = sp(h); c = sp(b); c.addChild(rect(0x40C0E0)); later.push([a, "reparent", c]); // 48 reparent into filtered ct parent
		h = cell(); a = sp(h, ct(0.5,1,1,1)); b = sp(a); b.addChild(rect(0x40C0E0)); later.push([a, "childct", b]); // 49 child ct changed later
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.filters = [CM]; a.addChild(rect(0x40C0E0)); later.push([a, "unfilters"]); // 50 child filters cleared later
		h = cell(); h.transform.colorTransform = ct(0.5,1,1,1); a = sp(h); a.addChild(rect(0x40C0E0)); later.push([a, "filters"]); // 51 child filters set later
		h = cell(); a = sp(h, ct(0.5,1,1,1)); a.cacheAsBitmap = true; b = sp(h); c = sp(b); c.addChild(rect(0x40C0E0)); later.push([a, "reparent", c]); // 52 reparent into cached ct parent
		h = cell(); later.push([h, "alpha"]);                                           // 53 alpha set later
		addEventListener(Event.ENTER_FRAME, onFrame);
	}
	private var frames:int = 0;
	private function onFrame(e:Event):void {
		if (++frames != 5) return;
		for each (var l:Array in later) {
			var t:Sprite = l[0];
			switch (l[1]) {
				case "ct": t.transform.colorTransform = ct(0.5,1,1,0.7,0,40,0); break;
				case "clearct": t.transform.colorTransform = new ColorTransform(); break;
				case "filters": t.filters = [CM]; break;
				case "unfilters": t.filters = []; break;
				case "cache": t.cacheAsBitmap = true; break;
				case "uncache": t.cacheAsBitmap = false; break;
				case "reparent": l[0].addChild(l[2]); break;
				case "childct": Sprite(l[2]).transform.colorTransform = ct(1,0.5,0.5,1); break;
				case "alpha": t.alpha = 0.4; break;
			}
		}
	}
}
}
