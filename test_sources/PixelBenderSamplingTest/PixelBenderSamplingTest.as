package {
    import flash.display.BitmapData;
    import flash.display.Shader;
    import flash.display.ShaderJob;
    import flash.display.Sprite;
    import flash.utils.ByteArray;

    public class PixelBenderSamplingTest extends Sprite {
        [Embed(source="sample_near.pbj", mimeType="application/octet-stream")]  private static const NearPbj:Class;
        [Embed(source="sample_lin.pbj", mimeType="application/octet-stream")]   private static const LinPbj:Class;
        [Embed(source="sample_multi.pbj", mimeType="application/octet-stream")] private static const MultiPbj:Class;
        [Embed(source="sample_mask_g.pbj", mimeType="application/octet-stream")] private static const MaskGPbj:Class;
        [Embed(source="sample_mask_ba.pbj", mimeType="application/octet-stream")] private static const MaskBAPbj:Class;

        private function approx(a:Number, b:Number, eps:Number = 1e-3):Boolean {
            return Math.abs(a - b) <= eps;
        }

        private function sampleVec(cls:Class, tex:Vector.<Number>, w:int, h:int, x:Number, y:Number):Vector.<Number> {
            var s:Shader = new Shader(new cls() as ByteArray);
            s.data.src.input = tex;
            s.data.src.width = w;
            s.data.src.height = h;
            s.data.coord.value = [x, y];
            var out:Vector.<Number> = new Vector.<Number>();
            new ShaderJob(s, out, 1, 1).start(true);
            return out;
        }

        private function sampleBmp(cls:Class, bm:BitmapData, x:Number, y:Number):Vector.<Number> {
            var s:Shader = new Shader(new cls() as ByteArray);
            s.data.src.input = bm;
            s.data.coord.value = [x, y];
            var out:Vector.<Number> = new Vector.<Number>();
            new ShaderJob(s, out, 1, 1).start(true);
            return out;
        }

        private function check4(label:String, v:Vector.<Number>, e0:Number, e1:Number, e2:Number, e3:Number):void {
            var ok:Boolean = approx(v[0], e0) && approx(v[1], e1) && approx(v[2], e2) && approx(v[3], e3);
            trace((ok ? "PASS " : "FAIL ") + label + " [" + v[0].toFixed(3) + "," + v[1].toFixed(3) + "," + v[2].toFixed(3) + "," + v[3].toFixed(3) + "]");
        }

        public function PixelBenderSamplingTest() {
            // 2x1 4-channel Vector texture: pixel 0 = (0,0,0,1), pixel 1 = (1,0.5,0.25,1)
            var tex:Vector.<Number> = new <Number>[0, 0, 0, 1,   1, 0.5, 0.25, 1];

            check4("texn center (0.5,0.5)", sampleVec(NearPbj, tex, 2, 1, 0.5, 0.5), 0, 0, 0, 1);
            check4("texn center (1.5,0.5)", sampleVec(NearPbj, tex, 2, 1, 1.5, 0.5), 1, 0.5, 0.25, 1);
            check4("texn frac (0.75,0.5)",  sampleVec(NearPbj, tex, 2, 1, 0.75, 0.5), 0, 0, 0, 1);
            // Vector input clamps OOB coordinates to edge in Flash Player
            check4("texn vec oob (-1,0.5)", sampleVec(NearPbj, tex, 2, 1, -1, 0.5), 0, 0, 0, 1);
            check4("texn vec oob (5,0.5)",  sampleVec(NearPbj, tex, 2, 1, 5, 0.5), 1, 0.5, 0.25, 1);

            check4("texb center (0.5,0.5)", sampleVec(LinPbj, tex, 2, 1, 0.5, 0.5), 0, 0, 0, 1);
            check4("texb mid (1.0,0.5)",    sampleVec(LinPbj, tex, 2, 1, 1.0, 0.5), 0.5, 0.25, 0.125, 1);
            check4("texb frac (0.75,0.5)",  sampleVec(LinPbj, tex, 2, 1, 0.75, 0.5), 0.25, 0.125, 0.0625, 1);
            check4("texb vec oob (-1,0.5)", sampleVec(LinPbj, tex, 2, 1, -1, 0.5), 0, 0, 0, 1);

            // BitmapData in ShaderJob clamps OOB sampling to edge in Flash Player
            var bm:BitmapData = new BitmapData(2, 1, true, 0xFF000000);
            bm.setPixel32(0, 0, 0xFFFF0000);
            bm.setPixel32(1, 0, 0xFF00FF00);
            check4("texn bmp oob (-1,0.5)", sampleBmp(NearPbj, bm, -1, 0.5), 1, 0, 0, 1);
            check4("texb bmp oob (5,0.5)",  sampleBmp(LinPbj, bm, 5, 0.5), 0, 1, 0, 1);

            // Multi-texture 1/2/3/4 channels
            var sM:Shader = new Shader(new MultiPbj() as ByteArray);
            sM.data.t1ch.input = new <Number>[0.1]; sM.data.t1ch.width = 1; sM.data.t1ch.height = 1;
            sM.data.t2ch.input = new <Number>[0.2, 0.3]; sM.data.t2ch.width = 1; sM.data.t2ch.height = 1;
            sM.data.t3ch.input = new <Number>[0.4, 0.5, 0.6]; sM.data.t3ch.width = 1; sM.data.t3ch.height = 1;
            sM.data.t4ch.input = new <Number>[0.7, 0.8, 0.9, 1.0]; sM.data.t4ch.width = 1; sM.data.t4ch.height = 1;
            var outM:Vector.<Number> = new Vector.<Number>();
            new ShaderJob(sM, outM, 1, 1).start(true);
            check4("multi 1/2/3/4ch", outM, 0.1, 0.3, 0.6, 1.0);

            var sG:Shader = new Shader(new MaskGPbj() as ByteArray);
            sG.data.src.input = new <Number>[0.75];
            sG.data.src.width = 1;
            sG.data.src.height = 1;
            var outG:Vector.<Number> = new Vector.<Number>();
            new ShaderJob(sG, outG, 1, 1).start(true);
            check4("texn 1ch into f1.g", outG, 0, 0.75, 0, 0);

            var sBA:Shader = new Shader(new MaskBAPbj() as ByteArray);
            sBA.data.src.input = new <Number>[0.1, 0.2, 0.3, 0.4];
            sBA.data.src.width = 1;
            sBA.data.src.height = 1;
            var outBA:Vector.<Number> = new Vector.<Number>();
            new ShaderJob(sBA, outBA, 1, 1).start(true);
            check4("texn 4ch into f1.ba", outBA, 0, 0, 0.1, 0.2);

            trace("DONE");
        }
    }
}
