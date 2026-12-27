package {
    import flash.display.Shader;
    import flash.display.ShaderJob;
    import flash.display.Sprite;
    import flash.utils.ByteArray;

    public class PixelBenderOpcodesFlowTest extends Sprite {
        [Embed(source="cmp_ops.pbj", mimeType="application/octet-stream")]     private static const CmpPbj:Class;
        [Embed(source="logic_ops.pbj", mimeType="application/octet-stream")]   private static const LogicPbj:Class;
        [Embed(source="vec_cmp_ops.pbj", mimeType="application/octet-stream")] private static const VecCmpPbj:Class;
        [Embed(source="sel_op.pbj", mimeType="application/octet-stream")]      private static const SelPbj:Class;
        [Embed(source="nested_if.pbj", mimeType="application/octet-stream")]   private static const NestedIfPbj:Class;

        private function approx(a:Number, b:Number):Boolean { return Math.abs(a - b) <= 1e-4; }

        private function run(s:Shader):Vector.<Number> {
            var out:Vector.<Number> = new Vector.<Number>();
            new ShaderJob(s, out, 1, 1).start(true);
            return out;
        }

        private function check4(label:String, v:Vector.<Number>, e0:Number, e1:Number, e2:Number, e3:Number):void {
            var ok:Boolean = approx(v[0], e0) && approx(v[1], e1) && approx(v[2], e2) && approx(v[3], e3);
            trace((ok ? "PASS " : "FAIL ") + label + " [" + v.join(",") + "]");
        }

        public function PixelBenderOpcodesFlowTest() {
            // 1. equ, neq, ltn, lte
            var sCmp:Shader = new Shader(new CmpPbj() as ByteArray);
            sCmp.data.a.value = [3]; sCmp.data.b.value = [5];
            check4("cmp 3 vs 5", run(sCmp), 0, 1, 1, 1);
            sCmp.data.a.value = [5]; sCmp.data.b.value = [5];
            check4("cmp 5 vs 5", run(sCmp), 1, 0, 0, 1);
            sCmp.data.a.value = [7]; sCmp.data.b.value = [5];
            check4("cmp 7 vs 5", run(sCmp), 0, 1, 0, 0);

            // 2. and, or, xor, not
            var sLog:Shader = new Shader(new LogicPbj() as ByteArray);
            sLog.data.a.value = [1]; sLog.data.b.value = [0];
            check4("logic (1,0)", run(sLog), 0, 1, 1, -1);
            sLog.data.a.value = [1]; sLog.data.b.value = [1];
            check4("logic (1,1)", run(sLog), 1, 1, 0, -2);

            // 3. vequ, vneq, any, all
            var sVC:Shader = new Shader(new VecCmpPbj() as ByteArray);
            sVC.data.a.value = [1, 2, 3];
            sVC.data.b.value = [4, 5, 6];
            sVC.data.bv.value = [0, 1, 0];
            check4("veccmp diff/some", run(sVC), 0, 1, 1, 0);
            sVC.data.b.value = [1, 2, 3];
            sVC.data.bv.value = [1, 1, 1];
            check4("veccmp eq/all", run(sVC), 1, 0, 1, 1);

            // 4. sel
            var sSel:Shader = new Shader(new SelPbj() as ByteArray);
            sSel.data.c1.value = [1]; sSel.data.c2.value = [0];
            check4("sel (1,0)", run(sSel), 10, 20, 3, 4);
            sSel.data.c1.value = [0]; sSel.data.c2.value = [1];
            check4("sel (0,1)", run(sSel), 1, 2, 30, 40);

            // 5. nested if/else/end
            var sIf:Shader = new Shader(new NestedIfPbj() as ByteArray);
            var cases:Array = [[1, 1, 11], [1, 0, 10], [0, 1, 1], [0, 0, 0]];
            var ifOk:Boolean = true;
            for each (var c:Array in cases) {
                sIf.data.c1.value = [c[0]];
                sIf.data.c2.value = [c[1]];
                var r:Vector.<Number> = run(sIf);
                if (!approx(r[0], c[2])) ifOk = false;
            }
            trace((ifOk ? "PASS " : "FAIL ") + "nested if/else/end");

            trace("DONE");
        }
    }
}
