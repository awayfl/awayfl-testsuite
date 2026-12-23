package {
import flash.display.*;
import flash.filters.*;
import flash.geom.*;
[SWF(width="800", height="600", backgroundColor="#808080", frameRate="30")]
public class BlurCtTest extends Sprite {
	private var n:int = 0;
	private function ct(rm:Number, gm:Number, bm:Number, am:Number, ro:Number = 0, go:Number = 0, bo:Number = 0, ao:Number = 0):ColorTransform {
		return new ColorTransform(rm, gm, bm, am, ro, go, bo, ao);
	}
	private function rect(c:uint, a:Number = 1):Shape {
		var s:Shape = new Shape(); s.graphics.beginFill(c, a); s.graphics.drawRect(10, 10, 60, 50); s.graphics.endFill(); return s;
	}
	private function cell(content:Boolean = true):Sprite {
		var col:int = n % 8, row:int = int(n / 8); n++;
		var h:Sprite = new Sprite(); h.x = col * 100; h.y = row * 80; addChild(h);
		if (content) h.addChild(rect(0xC8A050));
		return h;
	}
	private function sp(p:DisplayObjectContainer, t:ColorTransform = null):Sprite {
		var s:Sprite = new Sprite(); if (t) s.transform.colorTransform = t; p.addChild(s); return s;
	}
	private var B:BlurFilter = new BlurFilter(4, 4, 1);
	public function BlurCtTest() {
		var h:Sprite, a:Sprite;
		h = cell(); h.filters = [B];                                                       // 0 blur only
		h = cell(); h.filters = [B]; h.transform.colorTransform = ct(0.5,0.5,1,1);          // 1 blur + ct mult
		h = cell(); h.filters = [B]; h.transform.colorTransform = ct(1,1,1,1,0,0,60);       // 2 blur + ct offset
		h = cell(); h.filters = [B]; h.alpha = 0.5;                                         // 3 blur + alpha
		h = cell(false); h.filters = [B]; a = sp(h, ct(1,1,1,1,0,0,60)); a.addChild(rect(0x40C0E0)); // 4 blur, child ct offset
		h = cell(false); h.filters = [B]; h.transform.colorTransform = ct(0.5,0.5,1,1); a = sp(h, ct(1,1,1,1,0,0,60)); a.addChild(rect(0x40C0E0)); // 5 = cell 24
		h = cell(false); h.filters = [B]; h.transform.colorTransform = ct(0.5,0.5,1,1); a = sp(h); a.addChild(rect(0x40C0E0)); // 6 blur + parent ct, child plain
		h = cell(false); h.filters = [B]; a = sp(h, ct(0.5,0.5,1,1)); a.addChild(rect(0x40C0E0)); // 7 blur, child ct mult
		h = cell(); h.filters = [new BlurFilter(8, 8, 2)]; h.transform.colorTransform = ct(1,0.5,0.5,0.7,30,0,0,0); // 8 quality 2 + ct
		h = cell(false); h.filters = [B]; h.transform.colorTransform = ct(1,1,1,1,0,0,60); a = sp(h); a.addChild(rect(0x40C0E0)); // 9 blur + parent offset, child plain
		h = cell(); h.cacheAsBitmap = true; h.transform.colorTransform = ct(0.5,0.5,1,1); h.filters = [B]; // 10 cached + blur + ct
		h = cell(); h.filters = [new GlowFilter(0xFF0000, 1, 6, 6, 2, 1)]; h.transform.colorTransform = ct(0.5,0.5,1,1); // 11 glow + ct
		h = cell(); h.filters = [new DropShadowFilter(6, 45, 0, 1, 4, 4, 1, 1)]; h.transform.colorTransform = ct(0.5,1,1,0.8); // 12 shadow + ct
	}
}
}
