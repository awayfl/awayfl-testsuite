package {
    import flash.display.Bitmap;
    import flash.display.BitmapData;
    import flash.display.Shader;
    import flash.display.Sprite;
    import flash.filters.ShaderFilter;
    import flash.geom.Point;
    import flash.utils.ByteArray;

    public class PixelBenderShaderFilterTest extends Sprite {
        [Embed(source="tint_shift.pbj", mimeType="application/octet-stream")]
        private static const TintShiftPbj:Class;

        private function chNear(a:uint, b:uint, tol:int = 3):Boolean {
            return Math.abs(int(a) - int(b)) <= tol;
        }

        private function pxNear(actual:uint, expA:uint, expR:uint, expG:uint, expB:uint):Boolean {
            return chNear((actual >>> 24) & 0xFF, expA)
                && chNear((actual >>> 16) & 0xFF, expR)
                && chNear((actual >>> 8) & 0xFF, expG)
                && chNear(actual & 0xFF, expB);
        }

        private function check(label:String, cond:Boolean, detail:String = ""):void {
            trace((cond ? "PASS " : "FAIL ") + label + (detail ? " (" + detail + ")" : ""));
        }

        public function PixelBenderShaderFilterTest() {
            var src:BitmapData = new BitmapData(8, 8, true, 0xFF8040C0);

            // 1. Bitmap.filters + BitmapData.draw
            var s1:Shader = new Shader(new TintShiftPbj() as ByteArray);
            s1.data.tint.value = [0.5, 1.0, 0.5, 1.0];
            var f1:ShaderFilter = new ShaderFilter(s1);
            var bmp:Bitmap = new Bitmap(src);
            bmp.filters = [f1];
            var drawn:BitmapData = new BitmapData(8, 8, true, 0);
            drawn.draw(bmp);
            var pDraw:uint = drawn.getPixel32(4, 4);
            check("Bitmap.filters draw", pxNear(pDraw, 255, 64, 64, 96), pDraw.toString(16));

            // 2. BitmapData.applyFilter
            var applied:BitmapData = new BitmapData(8, 8, true, 0);
            applied.applyFilter(src, src.rect, new Point(0, 0), f1);
            var pApp:uint = applied.getPixel32(4, 4);
            check("applyFilter", pxNear(pApp, 255, 64, 64, 96), pApp.toString(16));

            // 3. Extensions (shift by +2,+2 with right/bottomExtension=4)
            var sExt:Shader = new Shader(new TintShiftPbj() as ByteArray);
            sExt.data.tint.value = [1, 1, 1, 1];
            sExt.data.offset.value = [2, 2];
            var fExt:ShaderFilter = new ShaderFilter(sExt);
            fExt.leftExtension = 0;
            fExt.topExtension = 0;
            fExt.rightExtension = 4;
            fExt.bottomExtension = 4;
            check("extensions props", fExt.rightExtension == 4 && fExt.bottomExtension == 4);
            var bmpExt:Bitmap = new Bitmap(src);
            bmpExt.filters = [fExt];
            var extOut:BitmapData = new BitmapData(12, 12, true, 0);
            extOut.draw(bmpExt);
            var pInside:uint = extOut.getPixel32(9, 9);
            var pOrigin:uint = extOut.getPixel32(0, 0);
            check("extensions shifted pixel", pxNear(pInside, 255, 128, 64, 192) && pOrigin == 0,
                "inside=" + pInside.toString(16) + " origin=" + pOrigin.toString(16));

            // 4. DisplayObject.filters copy-on-assign semantics
            s1.data.tint.value = [0, 0, 0, 1];
            // bmp.filters was not reassigned, so draw(bmp) still uses old tint (0.5, 1, 0.5, 1)
            var copy1:BitmapData = new BitmapData(8, 8, true, 0);
            copy1.draw(bmp);
            var pCopy1:uint = copy1.getPixel32(4, 4);
            // Reassign bmp.filters -> picks up new tint (0, 0, 0, 1)
            bmp.filters = [f1];
            var copy2:BitmapData = new BitmapData(8, 8, true, 0);
            copy2.draw(bmp);
            var pCopy2:uint = copy2.getPixel32(4, 4);
            check("filters copy-on-assign", pxNear(pCopy1, 255, 64, 64, 96) && pxNear(pCopy2, 255, 0, 0, 0),
                "before=" + pCopy1.toString(16) + " after=" + pCopy2.toString(16));

            // 5. Non-origin Sprite bounds
            var sp:Sprite = new Sprite();
            sp.graphics.beginFill(0xff0000);
            sp.graphics.drawRect(20, 20, 30, 30);
            sp.graphics.endFill();
            var sPass:Shader = new Shader(new TintShiftPbj() as ByteArray);
            sPass.data.tint.value = [1, 1, 1, 1];
            sp.filters = [new ShaderFilter(sPass)];
            var offOut:BitmapData = new BitmapData(80, 80, true, 0);
            offOut.draw(sp);
            var pOff:uint = offOut.getPixel32(35, 35);
            check("non-origin sprite draw", pOff == 0xffff0000, pOff.toString(16));

            trace("DONE");
        }
    }
}
