package {
    import flash.display.Sprite;
    import flash.display.Stage3D;
    import flash.display.StageAlign;
    import flash.display.StageQuality;
    import flash.display.StageScaleMode;
    import flash.display3D.Context3D;
    import flash.display3D.Context3DProgramType;
    import flash.display3D.Context3DVertexBufferFormat;
    import flash.display3D.IndexBuffer3D;
    import flash.display3D.Program3D;
    import flash.display3D.VertexBuffer3D;
    import flash.events.Event;
    import flash.utils.ByteArray;
    import flash.utils.Endian;

    public class Stage3DTriangleTest extends Sprite {
        private var s3d:Stage3D;
        private var ctx:Context3D;
        private var vb:VertexBuffer3D;
        private var ib:IndexBuffer3D;
        private var prog:Program3D;

        public function Stage3DTriangleTest() {
            stage.scaleMode = StageScaleMode.NO_SCALE;
            stage.align = StageAlign.TOP_LEFT;
            stage.quality = StageQuality.LOW;

            // 2D overlay square in top-left
            graphics.beginFill(0xffffff);
            graphics.drawRect(16, 16, 48, 48);
            graphics.endFill();

            s3d = stage.stage3Ds[0];
            s3d.addEventListener(Event.CONTEXT3D_CREATE, onCtx);
            s3d.requestContext3D();
        }

        private function agalHeader(isFrag:Boolean):ByteArray {
            var ba:ByteArray = new ByteArray();
            ba.endian = Endian.LITTLE_ENDIAN;
            ba.writeByte(0xa0);
            ba.writeUnsignedInt(1);
            ba.writeByte(0xa1);
            ba.writeByte(isFrag ? 1 : 0);
            return ba;
        }

        private function writeMov(ba:ByteArray, dstType:uint, srcType:uint):void {
            ba.writeUnsignedInt(0);
            ba.writeShort(0); ba.writeByte(0x0f); ba.writeByte(dstType);
            ba.writeShort(0); ba.writeByte(0); ba.writeByte(0xe4); ba.writeByte(srcType); ba.writeByte(0); ba.writeShort(0);
            ba.writeUnsignedInt(0); ba.writeUnsignedInt(0);
        }

        private function onCtx(e:Event):void {
            ctx = s3d.context3D;
            ctx.configureBackBuffer(256, 256, 0, true);

            var vs:ByteArray = agalHeader(false);
            writeMov(vs, 3, 0); // mov op, va0
            var fs:ByteArray = agalHeader(true);
            writeMov(fs, 3, 1); // mov oc, fc0
            prog = ctx.createProgram();
            prog.upload(vs, fs);

            vb = ctx.createVertexBuffer(8, 2);
            vb.uploadFromVector(new <Number>[
                -0.5,  0.5,   0.5,  0.5,   0.5, -0.5,  -0.5, -0.5,
                 0.0,  0.0,   0.75, 0.0,   0.75,-0.75,  0.0, -0.75
            ], 0, 8);
            ib = ctx.createIndexBuffer(6);
            ib.uploadFromVector(new <uint>[0, 1, 2, 0, 2, 3], 0, 6);

            render();
            addEventListener(Event.ENTER_FRAME, function(ev:Event):void { render(); });
        }

        private function render():void {
            if (!ctx) return;
            ctx.clear(0.1, 0.2, 0.6, 1.0);
            ctx.setProgram(prog);
            ctx.setVertexBufferAt(0, vb, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 0, new <Number>[1, 0.2, 0.2, 1]);
            ctx.drawTriangles(ib, 0, 2);
            ctx.setVertexBufferAt(0, vb, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 0, new <Number>[0.2, 0.9, 0.3, 1]);
            var ib2:IndexBuffer3D = ctx.createIndexBuffer(6);
            ib2.uploadFromVector(new <uint>[4, 5, 6, 4, 6, 7], 0, 6);
            ctx.drawTriangles(ib2, 0, 2);
            ib2.dispose();
            ctx.present();
        }
    }
}
