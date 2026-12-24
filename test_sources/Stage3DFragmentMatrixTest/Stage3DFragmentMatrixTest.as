package {
    import flash.display.BitmapData;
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

    // Starling filters use m44 in the fragment shader (Masks: 'vc' undeclared).
    public class Stage3DFragmentMatrixTest extends Sprite {
        private var ctx:Context3D;

        public function Stage3DFragmentMatrixTest() {
            stage.scaleMode = StageScaleMode.NO_SCALE;
            stage.align = StageAlign.TOP_LEFT;
            stage.quality = StageQuality.LOW;
            var s3d:Stage3D = stage.stage3Ds[0];
            s3d.addEventListener(Event.CONTEXT3D_CREATE, onContextCreated);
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

        private function writeOp(ba:ByteArray, op:uint, dstReg:uint, dstMask:uint, dstType:uint,
                                 s1Reg:uint, s1Swiz:uint, s1Type:uint,
                                 s2Reg:uint = 0, s2Swiz:uint = 0, s2Type:uint = 0):void {
            ba.writeUnsignedInt(op);
            ba.writeShort(dstReg);
            ba.writeByte(dstMask);
            ba.writeByte(dstType);
            ba.writeShort(s1Reg);
            ba.writeByte(0);
            ba.writeByte(s1Swiz);
            ba.writeByte(s1Type);
            ba.writeByte(0);
            ba.writeShort(0);
            ba.writeShort(s2Reg);
            ba.writeByte(0);
            ba.writeByte(s2Swiz);
            ba.writeByte(s2Type);
            ba.writeByte(0);
            ba.writeShort(0);
        }

        private function hex(c:uint):String {
            var s:String = (c & 0xffffff).toString(16);
            while (s.length < 6) s = "0" + s;
            return "0x" + s;
        }

        private function onContextCreated(e:Event):void {
            ctx = Stage3D(e.target).context3D;
            ctx.configureBackBuffer(256, 256, 0, true);

            var vb:VertexBuffer3D = ctx.createVertexBuffer(4, 2);
            vb.uploadFromVector(new <Number>[-1, 1, 1, 1, 1, -1, -1, -1], 0, 4);
            var ib:IndexBuffer3D = ctx.createIndexBuffer(6);
            ib.uploadFromVector(new <uint>[0, 1, 2, 0, 2, 3], 0, 6);

            var vs:ByteArray = agalHeader(false);
            writeOp(vs, 0x00, 0, 0x0f, 3, 0, 0xe4, 0); // mov op, va0

            // swap matrix in fc0-fc3: (x,y,z,w) -> (y,x,w,z); input fc4 = (1,0,0,1)
            var m:Vector.<Number> = new <Number>[0, 1, 0, 0,  1, 0, 0, 0,  0, 0, 0, 1,  0, 0, 1, 0];
            var bd:BitmapData = new BitmapData(256, 256, false, 0);

            var fs44:ByteArray = agalHeader(true);
            writeOp(fs44, 0x00, 0, 0x0f, 2, 4, 0xe4, 1);             // mov ft0, fc4
            writeOp(fs44, 0x18, 0, 0x0f, 3, 0, 0xe4, 2, 0, 0xe4, 1); // m44 oc, ft0, fc0
            var p44:Program3D = ctx.createProgram();
            try {
                p44.upload(vs, fs44);
                ctx.clear(0, 0, 0, 1);
                ctx.setProgram(p44);
                ctx.setVertexBufferAt(0, vb, 0, Context3DVertexBufferFormat.FLOAT_2);
                ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 0, m, 4);
                ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 4, new <Number>[1, 0, 0, 1]);
                ctx.drawTriangles(ib);
                ctx.drawToBitmapData(bd);
                trace("m44 frag=" + hex(bd.getPixel(128, 128)));
            } catch (err:Error) {
                trace("m44 frag error: " + err.message.split("\n")[0]);
            }

            var fs34:ByteArray = agalHeader(true);
            writeOp(fs34, 0x00, 0, 0x0f, 2, 4, 0xe4, 1);             // mov ft0, fc4
            writeOp(fs34, 0x00, 1, 0x0f, 2, 4, 0xe4, 1);             // mov ft1, fc4
            writeOp(fs34, 0x19, 1, 0x07, 2, 0, 0xe4, 2, 0, 0xe4, 1); // m43 ft1.xyz, ft0, fc0
            writeOp(fs34, 0x00, 0, 0x0f, 3, 1, 0xe4, 2);             // mov oc, ft1
            var p34:Program3D = ctx.createProgram();
            try {
                p34.upload(vs, fs34);
                ctx.clear(0, 0, 0, 1);
                ctx.setProgram(p34);
                ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 0, m, 4);
                ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 4, new <Number>[1, 0, 0, 1]);
                ctx.drawTriangles(ib);
                ctx.drawToBitmapData(bd);
                trace("m43 frag=" + hex(bd.getPixel(128, 128)));
            } catch (err2:Error) {
                trace("m43 frag error: " + err2.message.split("\n")[0]);
            }
            trace("DONE");
        }
    }
}
