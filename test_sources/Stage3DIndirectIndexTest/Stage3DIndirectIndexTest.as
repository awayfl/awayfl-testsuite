package {
    import flash.display.BitmapData;
    import flash.display.Sprite;
    import flash.display.Stage3D;
    import flash.display3D.Context3D;
    import flash.display3D.Context3DVertexBufferFormat;
    import flash.display3D.IndexBuffer3D;
    import flash.display3D.Program3D;
    import flash.display3D.VertexBuffer3D;
    import flash.events.Event;
    import flash.utils.ByteArray;
    import flash.utils.Endian;

    // va1 used only as indirect index register in vc[va1.x+offset].
    public class Stage3DIndirectIndexTest extends Sprite {
        private var ctx:Context3D;
        private var vb:VertexBuffer3D;
        private var ib:IndexBuffer3D;

        public function Stage3DIndirectIndexTest() {
            var s3d:Stage3D = stage.stage3Ds[0];
            s3d.addEventListener(Event.CONTEXT3D_CREATE, onContextCreated);
            s3d.requestContext3D();
        }

        private function onContextCreated(e:Event):void {
            ctx = Stage3D(e.target).context3D;
            ctx.configureBackBuffer(256, 256, 0, true);
            vb = ctx.createVertexBuffer(4, 3);
            vb.uploadFromVector(new <Number>[-1, 1, 1,  1, 1, 1,  1, -1, 1,  -1, -1, 1], 0, 4);
            ib = ctx.createIndexBuffer(6);
            ib.uploadFromVector(new <uint>[0, 1, 2, 0, 2, 3], 0, 6);

            run("vertex indirect +0", 0);
            run("vertex indirect +1", 1);
            trace("DONE");
        }

        private function run(label:String, offset:int):void {
            var vs:ByteArray = hdr(false);
            op(vs, 0x00, 0, 0x0f, 3, 0, 0xe4, 0);          // mov op, va0
            indirect(vs, 0x00, 0, 0x0f, 4, 1, 0, offset);  // mov v0, vc[va1.x+offset]
            var fs:ByteArray = hdr(true);
            op(fs, 0x00, 0, 0x0f, 3, 0, 0xe4, 4);          // mov oc, v0
            try {
                var p:Program3D = ctx.createProgram();
                p.upload(vs, fs);
                ctx.clear(0, 0, 0, 1);
                ctx.setProgram(p);
                ctx.setVertexBufferAt(0, vb, 0, Context3DVertexBufferFormat.FLOAT_2);
                ctx.setVertexBufferAt(1, vb, 2, Context3DVertexBufferFormat.FLOAT_1);
                ctx.setProgramConstantsFromVector("vertex", 0, new <Number>[0, 0, 0, 1]);
                ctx.setProgramConstantsFromVector("vertex", 1, new <Number>[1, 0.5, 0, 1]);
                ctx.setProgramConstantsFromVector("vertex", 2, new <Number>[0, 0.5, 1, 1]);
                ctx.drawTriangles(ib);
                var bd:BitmapData = new BitmapData(256, 256, false, 0);
                ctx.drawToBitmapData(bd);
                trace(label + "=" + hex(bd.getPixel(128, 128)));
            } catch (err:Error) {
                trace(label + " error: " + err.message.split("\n")[0]);
            }
            ctx.setVertexBufferAt(1, null);
        }

        private function hdr(f:Boolean):ByteArray {
            var ba:ByteArray = new ByteArray();
            ba.endian = Endian.LITTLE_ENDIAN;
            ba.writeByte(0xa0); ba.writeUnsignedInt(1); ba.writeByte(0xa1); ba.writeByte(f ? 1 : 0);
            return ba;
        }

        private function op(ba:ByteArray, o:uint, d:uint, dm:uint, dt:uint, s1:uint, s1s:uint, s1t:uint):void {
            ba.writeUnsignedInt(o);
            ba.writeShort(d); ba.writeByte(dm); ba.writeByte(dt);
            ba.writeShort(s1); ba.writeByte(0); ba.writeByte(s1s); ba.writeByte(s1t); ba.writeByte(0); ba.writeShort(0);
            ba.writeShort(0); ba.writeByte(0); ba.writeByte(0); ba.writeByte(0); ba.writeByte(0); ba.writeShort(0);
        }

        private function indirect(ba:ByteArray, o:uint, d:uint, dm:uint, dt:uint, indexReg:uint, indexType:uint, offset:int):void {
            ba.writeUnsignedInt(o);
            ba.writeShort(d); ba.writeByte(dm); ba.writeByte(dt);
            ba.writeShort(indexReg); ba.writeByte(offset); ba.writeByte(0xe4); ba.writeByte(1); ba.writeByte(indexType); ba.writeByte(0); ba.writeByte(0x80);
            ba.writeShort(0); ba.writeByte(0); ba.writeByte(0); ba.writeByte(0); ba.writeByte(0); ba.writeShort(0);
        }

        private function hex(c:uint):String {
            var s:String = (c & 0xffffff).toString(16);
            while (s.length < 6) s = "0" + s;
            return "0x" + s;
        }
    }
}
