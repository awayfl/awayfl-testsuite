package {
    import flash.display.Shader;
    import flash.display.ShaderJob;
    import flash.display.Sprite;
    import flash.utils.ByteArray;

    public class PixelBenderShaderJobVectorTest extends Sprite {
        [Embed(source="outcoord_vec4.pbj", mimeType="application/octet-stream")]
        private static const OutCoordPbj:Class;

        [Embed(source="vec3_blend.pbj", mimeType="application/octet-stream")]
        private static const BlendPbj:Class;

        [Embed(source="WaveDisplacement.pbj", mimeType="application/octet-stream")]
        private static const WavePbj:Class;

        private function approx(a:Number, b:Number, eps:Number = 1e-4):Boolean {
            return Math.abs(a - b) <= eps;
        }

        private function check(label:String, cond:Boolean, detail:String = ""):void {
            trace((cond ? "PASS " : "FAIL ") + label + (detail ? " (" + detail + ")" : ""));
        }

        public function PixelBenderShaderJobVectorTest() {
            // 1. outCoord (0.5, 0.5) pixel center + 4-channel Vector target auto-enlarge
            var s1:Shader = new Shader(new OutCoordPbj() as ByteArray);
            s1.data.extra.value = [7.5, -2.25];
            var out1:Vector.<Number> = new Vector.<Number>();
            var job1:ShaderJob = new ShaderJob(s1, out1, 3, 2);
            job1.start(true);
            check("out1 length", out1.length == 24, String(out1.length));
            var ocOk:Boolean = true;
            for (var y:int = 0; y < 2; y++) {
                for (var x:int = 0; x < 3; x++) {
                    var idx:int = (y * 3 + x) * 4;
                    if (!approx(out1[idx], x + 0.5) || !approx(out1[idx + 1], y + 0.5)
                        || !approx(out1[idx + 2], 7.5) || !approx(out1[idx + 3], -2.25)) {
                        ocOk = false;
                    }
                }
            }
            check("outCoord 3x2", ocOk);

            // 2. 3-channel multi-input Vector.<Number> blend
            var s2:Shader = new Shader(new BlendPbj() as ByteArray);
            var bufA:Vector.<Number> = new <Number>[
                1, 2, 3,   4, 5, 6,
                7, 8, 9,  10, 11, 12
            ];
            var bufB:Vector.<Number> = new <Number>[
                10, 20, 30,   40, 50, 60,
                70, 80, 90,  100, 110, 120
            ];
            s2.data.texA.input = bufA;
            s2.data.texA.width = 2;
            s2.data.texA.height = 2;
            s2.data.texB.input = bufB;
            s2.data.texB.width = 2;
            s2.data.texB.height = 2;
            s2.data.weight.value = [0.25];
            var out2:Vector.<Number> = new Vector.<Number>();
            new ShaderJob(s2, out2, 2, 2).start(true);
            check("out2 length", out2.length == 12, String(out2.length));
            var bOk:Boolean = true;
            for (var i:int = 0; i < 12; i++) {
                var exp:Number = bufA[i] * 0.75 + bufB[i] * 0.25;
                if (!approx(out2[i], exp)) bOk = false;
            }
            check("vec3 blend", bOk);

            // 3. Real Away3D WaveDisplacement kernel on 4x4 grid
            var s3:Shader = new Shader(new WavePbj() as ByteArray);
            var cur:Vector.<Number> = new Vector.<Number>(4 * 4 * 3);
            var prev:Vector.<Number> = new Vector.<Number>(4 * 4 * 3);
            for (y = 0; y < 4; y++) {
                for (x = 0; x < 4; x++) {
                    idx = (y * 4 + x) * 3;
                    cur[idx] = x;
                    cur[idx + 1] = y;
                    cur[idx + 2] = (x == 1 && y == 1) ? 1.0 : 0.0;
                    prev[idx] = x;
                    prev[idx + 1] = y;
                    prev[idx + 2] = (x == 1 && y == 1) ? 0.5 : 0.0;
                }
            }
            s3.data.currentBuffer.input = cur;
            s3.data.currentBuffer.width = 4;
            s3.data.currentBuffer.height = 4;
            s3.data.previousBuffer.input = prev;
            s3.data.previousBuffer.width = 4;
            s3.data.previousBuffer.height = 4;
            s3.data.k1.value = [1.5];
            s3.data.k2.value = [-0.5];
            s3.data.k3.value = [0.25];
            s3.data.dims.value = [3, 3];
            var out3:Vector.<Number> = new Vector.<Number>();
            new ShaderJob(s3, out3, 4, 4).start(true);
            // Cell (1,1): k1*1.0 + k2*0.5 + k3*(0+0+0+0) = 1.25
            // Cell (2,1): k1*0 + k2*0 + k3*(1.0+0+0+0) = 0.25
            // Border (0,0): 0
            var c11:Number = out3[(1 * 4 + 1) * 3 + 2];
            var c21:Number = out3[(1 * 4 + 2) * 3 + 2];
            var c00:Number = out3[2];
            check("WaveDisplacement",
                out3.length == 48 && approx(c11, 1.25) && approx(c21, 0.25) && approx(c00, 0.0)
                && approx(out3[(1 * 4 + 1) * 3], 1) && approx(out3[(1 * 4 + 1) * 3 + 1], 1),
                "c11=" + c11 + " c21=" + c21 + " c00=" + c00);

            trace("DONE");
        }
    }
}
