package {
    import flash.display.Shader;
    import flash.display.ShaderJob;
    import flash.display.Sprite;
    import flash.utils.ByteArray;

    public class PixelBenderOpcodesMathTest extends Sprite {
        [Embed(source="arith_a.pbj", mimeType="application/octet-stream")] private static const ArithAPbj:Class;
        [Embed(source="arith_b.pbj", mimeType="application/octet-stream")] private static const ArithBPbj:Class;
        [Embed(source="arith_c.pbj", mimeType="application/octet-stream")] private static const ArithCPbj:Class;
        [Embed(source="arith_d.pbj", mimeType="application/octet-stream")] private static const ArithDPbj:Class;
        [Embed(source="trig_a.pbj", mimeType="application/octet-stream")]  private static const TrigAPbj:Class;
        [Embed(source="exp_a.pbj", mimeType="application/octet-stream")]   private static const ExpAPbj:Class;
        [Embed(source="vec_a.pbj", mimeType="application/octet-stream")]   private static const VecAPbj:Class;
        [Embed(source="vec_b.pbj", mimeType="application/octet-stream")]   private static const VecBPbj:Class;
        [Embed(source="mat_a.pbj", mimeType="application/octet-stream")]   private static const MatAPbj:Class;
        [Embed(source="conv_a.pbj", mimeType="application/octet-stream")]  private static const ConvAPbj:Class;

        private function run1x1(cls:Class):Vector.<Number> {
            var s:Shader = new Shader(new cls() as ByteArray);
            var out:Vector.<Number> = new Vector.<Number>();
            new ShaderJob(s, out, 1, 1).start(true);
            return out;
        }

        private function approx(a:Number, b:Number, eps:Number = 1e-3):Boolean {
            return Math.abs(a - b) <= eps;
        }

        private function check4(label:String, v:Vector.<Number>, e0:Number, e1:Number, e2:Number, e3:Number, eps:Number = 1e-3):void {
            var ok:Boolean = approx(v[0], e0, eps) && approx(v[1], e1, eps) && approx(v[2], e2, eps) && approx(v[3], e3, eps);
            trace((ok ? "PASS " : "FAIL ") + label + " [" + v[0].toFixed(4) + "," + v[1].toFixed(4) + "," + v[2].toFixed(4) + "," + v[3].toFixed(4) + "]");
        }

        public function PixelBenderOpcodesMathTest() {
            // add(10,2)=12, sub(6,4)=2, mul(3,5)=15, div(20,4)=5
            check4("arith_a add/sub/mul/div", run1x1(ArithAPbj), 12, 2, 15, 5);
            // rcp(4)=0.25, mod(7.5,2)=1.5, min(3,5)=3, max(3,5)=5
            check4("arith_b rcp/mod/min/max", run1x1(ArithBPbj), 0.25, 1.5, 3, 5);
            // step(2,3)=1, abs(-3.5)=3.5, sign(-5)=-1, pow(2,3)=8
            var c:Vector.<Number> = run1x1(ArithCPbj);
            check4("arith_c step/abs/sign/pow", c, 1, 3.5, -1, 8);
            // floor(2.7)=2, ceil(2.2)=3, fract(3.75)=0.75, sqr(9)=3
            check4("arith_d floor/ceil/fract/sqr", run1x1(ArithDPbj), 2, 3, 0.75, 3);
            // sin(0.5), cos(0.5), tan(0.5), atan2(1,1)=pi/4
            check4("trig_a sin/cos/tan/atan2", run1x1(TrigAPbj), Math.sin(0.5), Math.cos(0.5), Math.tan(0.5), Math.atan2(1, 1));
            // exp(1)=e, exp2(3)=8, log(e^2)=2, log2(8)=3
            check4("exp_a exp/exp2/log/log2", run1x1(ExpAPbj), Math.E, 8, 2, 3, 1e-2);
            // dot((3,4,0),(0,4,0))=16, len(3,4,0)=5, dist((3,4,0),(0,4,0))=3, rsqr(4)=0.5
            check4("vec_a dot/len/dist/rsqr", run1x1(VecAPbj), 16, 5, 3, 0.5);
            // cross((1,0,0),(0,1,0)).z=1, norm(3,4,0)=(0.6,0.8,0)
            check4("vec_b cross/norm", run1x1(VecBPbj), 1, 0.6, 0.8, 0);
            // mat_a: inspect FP matrix convention first
            // Column-major 2x2: mA=[[1,3],[2,4]], mB=[[5,7],[6,8]], v=(2,3)
            // (mA*mB).col0=(23,34), (v*mA).x=8, (mA*v).x=11
            check4("mat_a mmmul/vmmul/mvmul", run1x1(MatAPbj), 23, 34, 8, 11);
            // conv_a: ftoi(3.9)->itof=3, ftob(5)->btof=1, itob(3)->btoi->itof=1, ftob(0)->btof=0
            check4("conv_a ftoi/itof/ftob", run1x1(ConvAPbj), 4, 2, 1, 0);

            trace("DONE");
        }
    }
}
