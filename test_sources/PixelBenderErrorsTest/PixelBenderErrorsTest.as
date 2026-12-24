package {
    import flash.display.Shader;
    import flash.display.ShaderJob;
    import flash.display.Sprite;
    import flash.utils.ByteArray;
    import flash.utils.Endian;

    public class PixelBenderErrorsTest extends Sprite {
        [Embed(source="req_input.pbj", mimeType="application/octet-stream")]
        private static const ReqInputPbj:Class;

        private function expectErr(label:String, fn:Function):void {
            try {
                fn();
                trace("FAIL " + label + " (no error)");
            } catch (e:Error) {
                trace("PASS " + label + " errorID=" + e.errorID + " name=" + e.name);
            }
        }

        public function PixelBenderErrorsTest() {
            // 1. Missing bytecode (#2171)
            expectErr("no bytecode", function():void {
                var s:Shader = new Shader();
                var out:Vector.<Number> = new Vector.<Number>();
                new ShaderJob(s, out, 2, 2).start(true);
            });

            // 2. Missing required input (#2164)
            expectErr("missing input", function():void {
                var s:Shader = new Shader(new ReqInputPbj() as ByteArray);
                var out:Vector.<Number> = new Vector.<Number>();
                new ShaderJob(s, out, 2, 2).start(true);
            });

            // 3. Null target
            expectErr("null target", function():void {
                var s:Shader = new Shader(new ReqInputPbj() as ByteArray);
                s.data.src.input = new <Number>[0, 0, 0, 0];
                s.data.src.width = 1;
                s.data.src.height = 1;
                new ShaderJob(s, null, 1, 1).start(true);
            });

            // 4. Invalid target type
            expectErr("invalid target", function():void {
                var s:Shader = new Shader(new ReqInputPbj() as ByteArray);
                s.data.src.input = new <Number>[0, 0, 0, 0];
                s.data.src.width = 1;
                s.data.src.height = 1;
                new ShaderJob(s, {}, 1, 1).start(true);
            });

            // 5. Vector input missing width/height (#2166)
            expectErr("vector missing dims", function():void {
                var s:Shader = new Shader(new ReqInputPbj() as ByteArray);
                s.data.src.input = new <Number>[0, 0, 0, 0];
                var out:Vector.<Number> = new Vector.<Number>();
                new ShaderJob(s, out, 1, 1).start(true);
            });

            // 6. Vector input size too small (#2165)
            expectErr("vector too small", function():void {
                var s:Shader = new Shader(new ReqInputPbj() as ByteArray);
                s.data.src.input = new <Number>[0, 0];
                s.data.src.width = 2;
                s.data.src.height = 2;
                var out:Vector.<Number> = new Vector.<Number>();
                new ShaderJob(s, out, 1, 1).start(true);
            });

            // 7. ByteArray input missing dims (#2166)
            expectErr("ba missing dims", function():void {
                var s:Shader = new Shader(new ReqInputPbj() as ByteArray);
                var ba:ByteArray = new ByteArray();
                ba.endian = Endian.LITTLE_ENDIAN;
                for (var i:int = 0; i < 4; i++) ba.writeFloat(0);
                s.data.src.input = ba;
                var out:Vector.<Number> = new Vector.<Number>();
                new ShaderJob(s, out, 1, 1).start(true);
            });

            // 8. ByteArray input too small (#2165)
            expectErr("ba too small", function():void {
                var s:Shader = new Shader(new ReqInputPbj() as ByteArray);
                var ba:ByteArray = new ByteArray();
                ba.endian = Endian.LITTLE_ENDIAN;
                ba.writeFloat(0);
                s.data.src.input = ba;
                s.data.src.width = 2;
                s.data.src.height = 2;
                var out:Vector.<Number> = new Vector.<Number>();
                new ShaderJob(s, out, 1, 1).start(true);
            });

            // 9. Invalid PBJ bytecode
            expectErr("invalid bytecode", function():void {
                var bad:ByteArray = new ByteArray();
                bad.writeByte(0xFF);
                bad.writeByte(0x01);
                new Shader(bad);
            });

            trace("DONE");
        }
    }
}
