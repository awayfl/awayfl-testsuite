package {
    import flash.display.BitmapData;
    import flash.display.Shader;
    import flash.display.ShaderJob;
    import flash.display.Sprite;
    import flash.events.Event;
    import flash.events.ShaderEvent;
    import flash.utils.ByteArray;
    import flash.utils.Endian;

    public class PixelBenderShaderJobByteArrayTest extends Sprite {
        [Embed(source="scale_ba.pbj", mimeType="application/octet-stream")]
        private static const ScalePbj:Class;

        private var shader:Shader;
        private var cancelledFired:Boolean = false;
        private var waitFrames:int = 0;

        private function approx(a:Number, b:Number, eps:Number = 1e-4):Boolean {
            return Math.abs(a - b) <= eps;
        }

        private function check(label:String, cond:Boolean, detail:String = ""):void {
            trace((cond ? "PASS " : "FAIL ") + label + (detail ? " (" + detail + ")" : ""));
        }

        private function makeSrcBA():ByteArray {
            var ba:ByteArray = new ByteArray();
            ba.endian = Endian.LITTLE_ENDIAN;
            for (var i:int = 0; i < 16; i++) {
                ba.writeFloat((i + 1) * 0.05);
            }
            ba.position = 0;
            return ba;
        }

        public function PixelBenderShaderJobByteArrayTest() {
            // 1. Sync ByteArray -> ByteArray (auto-enlarge)
            shader = new Shader(new ScalePbj() as ByteArray);
            shader.data.src.input = makeSrcBA();
            shader.data.src.width = 2;
            shader.data.src.height = 2;
            shader.data.gain.value = [2, 3, 4, 0.5];
            var outBA:ByteArray = new ByteArray();
            outBA.endian = Endian.LITTLE_ENDIAN;
            new ShaderJob(shader, outBA, 2, 2).start(true);
            outBA.position = 0;
            var gains:Array = [2, 3, 4, 0.5];
            var syncOk:Boolean = (outBA.length == 64);
            for (var i:int = 0; i < 16 && syncOk; i++) {
                var v:Number = outBA.readFloat();
                var exp:Number = ((i + 1) * 0.05) * gains[i % 4];
                if (!approx(v, exp)) syncOk = false;
            }
            check("sync ByteArray", syncOk, "len=" + outBA.length);

            runAsyncVector();
        }

        private function runAsyncVector():void {
            var vTarget:Vector.<Number> = new Vector.<Number>();
            var jVec:ShaderJob = new ShaderJob(shader, vTarget, 2, 2);
            jVec.addEventListener(ShaderEvent.COMPLETE, function(e:ShaderEvent):void {
                check("async Vector", e.vector === vTarget && e.byteArray == null && e.bitmapData == null
                    && vTarget.length == 16 && approx(vTarget[0], 0.1) && approx(vTarget[1], 0.3));
                runAsyncBA();
            });
            jVec.start(false);
        }

        private function runAsyncBA():void {
            var baTarget:ByteArray = new ByteArray();
            baTarget.endian = Endian.LITTLE_ENDIAN;
            var jBA:ShaderJob = new ShaderJob(shader, baTarget, 2, 2);
            jBA.addEventListener(ShaderEvent.COMPLETE, function(e:ShaderEvent):void {
                baTarget.position = 0;
                var f0:Number = baTarget.readFloat();
                check("async ByteArray", e.byteArray === baTarget && e.vector == null && e.bitmapData == null
                    && baTarget.length == 64 && approx(f0, 0.1));
                runAsyncBM();
            });
            jBA.start(false);
        }

        private function runAsyncBM():void {
            var bmTarget:BitmapData = new BitmapData(2, 2, true, 0);
            var jBM:ShaderJob = new ShaderJob(shader, bmTarget, 2, 2);
            jBM.addEventListener(ShaderEvent.COMPLETE, function(e:ShaderEvent):void {
                check("async BitmapData", e.bitmapData === bmTarget && e.vector == null && e.byteArray == null);
                runCancel();
            });
            jBM.start(false);
        }

        private function runCancel():void {
            var cancelTarget:ByteArray = new ByteArray();
            cancelTarget.endian = Endian.LITTLE_ENDIAN;
            var jCancel:ShaderJob = new ShaderJob(shader, cancelTarget, 64, 64);
            jCancel.addEventListener(ShaderEvent.COMPLETE, function(e:ShaderEvent):void {
                cancelledFired = true;
            });
            jCancel.start(false);
            jCancel.cancel();
            addEventListener(Event.ENTER_FRAME, onFrame);
        }

        private function onFrame(e:Event):void {
            waitFrames++;
            if (waitFrames >= 3) {
                removeEventListener(Event.ENTER_FRAME, onFrame);
                check("cancel no complete", !cancelledFired);
                trace("DONE");
            }
        }
    }
}
