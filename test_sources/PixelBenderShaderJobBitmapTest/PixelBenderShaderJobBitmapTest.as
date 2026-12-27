package {
    import flash.display.BitmapData;
    import flash.display.Shader;
    import flash.display.ShaderJob;
    import flash.display.Sprite;
    import flash.utils.ByteArray;

    public class PixelBenderShaderJobBitmapTest extends Sprite {
        [Embed(source="bm_rgba.pbj", mimeType="application/octet-stream")]
        private static const RgbaPbj:Class;

        [Embed(source="bm_rgb.pbj", mimeType="application/octet-stream")]
        private static const RgbPbj:Class;

        private function chNear(a:uint, b:uint, tol:int = 2):Boolean {
            return Math.abs(int(a) - int(b)) <= tol;
        }

        private function pxNear(actual:uint, expA:uint, expR:uint, expG:uint, expB:uint):Boolean {
            var a:uint = (actual >>> 24) & 0xFF;
            var r:uint = (actual >>> 16) & 0xFF;
            var g:uint = (actual >>> 8) & 0xFF;
            var b:uint = actual & 0xFF;
            return chNear(a, expA) && chNear(r, expR) && chNear(g, expG) && chNear(b, expB);
        }

        private function check(label:String, cond:Boolean, detail:String = ""):void {
            trace((cond ? "PASS " : "FAIL ") + label + (detail ? " (" + detail + ")" : ""));
        }

        public function PixelBenderShaderJobBitmapTest() {
            var src:BitmapData = new BitmapData(4, 1, true, 0);
            src.setPixel32(0, 0, 0xFF2080C0); // A=255, R=32, G=128, B=192
            src.setPixel32(1, 0, 0x80FF0040); // A=128, R=255, G=0, B=64
            src.setPixel32(2, 0, 0x00000000);
            src.setPixel32(3, 0, 0xFFFFFFFF);

            // 1. pixel4: out = (G+0.5, B-0.5, R+0.25, A), clamped [0,1]
            var s4:Shader = new Shader(new RgbaPbj() as ByteArray);
            s4.data.src.input = src;
            var dst4:BitmapData = new BitmapData(4, 1, true, 0);
            new ShaderJob(s4, dst4, 4, 1).start(true);
            var p0:uint = dst4.getPixel32(0, 0);
            var p1:uint = dst4.getPixel32(1, 0);
            var p2:uint = dst4.getPixel32(2, 0);
            var p3:uint = dst4.getPixel32(3, 0);
            // p0: R=clamp(128+128)=255, G=clamp(192-128)=64, B=clamp(32+64)=96, A=255
            check("pixel4 p0", pxNear(p0, 255, 255, 64, 96), p0.toString(16));
            // p1: A=128 (note premultiplied BitmapData stores unpremultiplied/premultiplied - verify!)
            trace("INFO pixel4 p1=" + p1.toString(16) + " p2=" + p2.toString(16) + " p3=" + p3.toString(16));
            // p3: R=clamp(255+128)=255, G=clamp(255-128)=127, B=clamp(255+64)=255, A=255
            check("pixel4 p3", pxNear(p3, 255, 255, 127, 255), p3.toString(16));

            // 2. pixel3: out = (1-R, 0.5, B), alpha becomes 0xFF
            var s3:Shader = new Shader(new RgbPbj() as ByteArray);
            s3.data.src.input = src;
            var dst3:BitmapData = new BitmapData(4, 1, true, 0);
            new ShaderJob(s3, dst3, 4, 1).start(true);
            var q0:uint = dst3.getPixel32(0, 0);
            var q2:uint = dst3.getPixel32(2, 0);
            check("pixel3 q0", pxNear(q0, 255, 223, 127, 192), q0.toString(16));
            check("pixel3 q2 alpha=FF", pxNear(q2, 255, 255, 127, 0), q2.toString(16));

            trace("DONE");
        }
    }
}
