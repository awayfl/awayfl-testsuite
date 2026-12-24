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

    // Tests in-place m33, m43, m44 where dest aliases src1 (as in Away3D ParticleBillboardNode).
    public class Stage3DInPlaceMatrixTest extends Sprite {
        private var ctx:Context3D;

        public function Stage3DInPlaceMatrixTest() {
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

            // Matrix in vc0..vc3:
            // row0 = (0, 1, 0, 0) -> out.x = in.y
            // row1 = (0, 0, 1, 0) -> out.y = in.z
            // row2 = (1, 0, 0, 0) -> out.z = in.x  (fails if in.x was clobbered by row0!)
            // row3 = (0, 0, 0, 1) -> out.w = in.w
            // Input vc4 = (1, 0, 0, 1) -> expected output = (0, 0, 1, 1) = 0x0000ff!
            // If m33/m43 clobbers vt0.x = 0 before computing vt0.z, output becomes (0, 0, 0, 1) = 0x000000!
            var mat:Vector.<Number> = new <Number>[
                0, 1, 0, 0,
                0, 0, 1, 0,
                1, 0, 0, 0,
                0, 0, 0, 1
            ];
            var inp:Vector.<Number> = new <Number>[1, 0, 0, 1];

            var fs:ByteArray = agalHeader(true);
            writeOp(fs, 0x00, 0, 0x0f, 3, 0, 0xe4, 4); // mov oc, v0

            var bd:BitmapData = new BitmapData(256, 256, false, 0);

            // 1. In-place m33 vt0.xyz, vt0.xyz, vc0
            var vsM33:ByteArray = agalHeader(false);
            writeOp(vsM33, 0x00, 0, 0x0f, 3, 0, 0xe4, 0);             // mov op, va0
            writeOp(vsM33, 0x00, 0, 0x0f, 2, 4, 0xe4, 1);             // mov vt0, vc4
            writeOp(vsM33, 0x17, 0, 0x07, 2, 0, 0xe4, 2, 0, 0xe4, 1); // m33 vt0.xyz, vt0, vc0
            writeOp(vsM33, 0x00, 0, 0x0f, 4, 0, 0xe4, 2);             // mov v0, vt0
            trace("m33 const=" + runProg(vsM33, fs, vb, ib, mat, inp, bd));

            // 2. In-place m33 with temp-register matrix: m33 vt0.xyz, vt0, vt1
            var vsM33Tmp:ByteArray = agalHeader(false);
            writeOp(vsM33Tmp, 0x00, 0, 0x0f, 3, 0, 0xe4, 0);             // mov op, va0
            writeOp(vsM33Tmp, 0x00, 0, 0x0f, 2, 4, 0xe4, 1);             // mov vt0, vc4
            writeOp(vsM33Tmp, 0x00, 1, 0x0f, 2, 0, 0xe4, 1);             // mov vt1, vc0
            writeOp(vsM33Tmp, 0x00, 2, 0x0f, 2, 1, 0xe4, 1);             // mov vt2, vc1
            writeOp(vsM33Tmp, 0x00, 3, 0x0f, 2, 2, 0xe4, 1);             // mov vt3, vc2
            writeOp(vsM33Tmp, 0x17, 0, 0x07, 2, 0, 0xe4, 2, 1, 0xe4, 2); // m33 vt0.xyz, vt0, vt1
            writeOp(vsM33Tmp, 0x00, 0, 0x0f, 4, 0, 0xe4, 2);             // mov v0, vt0
            trace("m33 temp=" + runProg(vsM33Tmp, fs, vb, ib, mat, inp, bd));

            // 3. In-place m43 vt0.xyz, vt0, vc0
            var vsM43:ByteArray = agalHeader(false);
            writeOp(vsM43, 0x00, 0, 0x0f, 3, 0, 0xe4, 0);             // mov op, va0
            writeOp(vsM43, 0x00, 0, 0x0f, 2, 4, 0xe4, 1);             // mov vt0, vc4
            writeOp(vsM43, 0x19, 0, 0x07, 2, 0, 0xe4, 2, 0, 0xe4, 1); // m43 vt0.xyz, vt0, vc0
            writeOp(vsM43, 0x00, 0, 0x0f, 4, 0, 0xe4, 2);             // mov v0, vt0
            trace("m43 const=" + runProg(vsM43, fs, vb, ib, mat, inp, bd));

            // 4. In-place m44 vt0, vt0, vc0
            var vsM44:ByteArray = agalHeader(false);
            writeOp(vsM44, 0x00, 0, 0x0f, 3, 0, 0xe4, 0);             // mov op, va0
            writeOp(vsM44, 0x00, 0, 0x0f, 2, 4, 0xe4, 1);             // mov vt0, vc4
            writeOp(vsM44, 0x18, 0, 0x0f, 2, 0, 0xe4, 2, 0, 0xe4, 1); // m44 vt0, vt0, vc0
            writeOp(vsM44, 0x00, 0, 0x0f, 4, 0, 0xe4, 2);             // mov v0, vt0
            trace("m44 const=" + runProg(vsM44, fs, vb, ib, mat, inp, bd));


            // 5. Default omitted destination mask (0x0f) for in-place m33/m43
            var vsM33Full:ByteArray = agalHeader(false);
            writeOp(vsM33Full, 0x00, 0, 0x0f, 3, 0, 0xe4, 0);             // mov op, va0
            writeOp(vsM33Full, 0x00, 0, 0x0f, 2, 4, 0xe4, 1);             // mov vt0, vc4
            writeOp(vsM33Full, 0x17, 0, 0x0f, 2, 0, 0xe4, 2, 0, 0xe4, 1); // m33 vt0, vt0, vc0
            writeOp(vsM33Full, 0x00, 0, 0x0f, 4, 0, 0xe4, 2);             // mov v0, vt0
            trace("m33 defaultMask=" + runProgSafe(vsM33Full, fs, vb, ib, mat, inp, bd));

            var vsM43Full:ByteArray = agalHeader(false);
            writeOp(vsM43Full, 0x00, 0, 0x0f, 3, 0, 0xe4, 0);             // mov op, va0
            writeOp(vsM43Full, 0x00, 0, 0x0f, 2, 4, 0xe4, 1);             // mov vt0, vc4
            writeOp(vsM43Full, 0x19, 0, 0x0f, 2, 0, 0xe4, 2, 0, 0xe4, 1); // m43 vt0, vt0, vc0
            writeOp(vsM43Full, 0x00, 0, 0x0f, 4, 0, 0xe4, 2);             // mov v0, vt0
            trace("m43 defaultMask=" + runProgSafe(vsM43Full, fs, vb, ib, mat, inp, bd));

            // 6. Default mask writing op directly
            var vsM33Op:ByteArray = agalHeader(false);
            writeOp(vsM33Op, 0x00, 0, 0x0f, 2, 4, 0xe4, 1);               // mov vt0, vc4
            writeOp(vsM33Op, 0x17, 0, 0x0f, 3, 0, 0xe4, 2, 0, 0xe4, 1);   // m33 op, vt0, vc0
            writeOp(vsM33Op, 0x00, 0, 0x0f, 4, 0, 0xe4, 2);               // mov v0, vt0
            trace("m33 op defaultMask=" + runProgSafe(vsM33Op, fs, vb, ib, mat, inp, bd));

            trace("DONE");
        }


        private function runProgSafe(vs:ByteArray, fs:ByteArray, vb:VertexBuffer3D, ib:IndexBuffer3D,
                                     mat:Vector.<Number>, inp:Vector.<Number>, bd:BitmapData):String {
            try {
                return runProg(vs, fs, vb, ib, mat, inp, bd);
            } catch (err:Error) {
                return "error:" + err.errorID + ":" + err.message.split("\n")[0];
            }
            return "error";
        }

        private function runProg(vs:ByteArray, fs:ByteArray, vb:VertexBuffer3D, ib:IndexBuffer3D,
                                 mat:Vector.<Number>, inp:Vector.<Number>, bd:BitmapData):String {
            var prog:Program3D = ctx.createProgram();
            prog.upload(vs, fs);
            ctx.clear(0, 0, 0, 1);
            ctx.setProgram(prog);
            ctx.setVertexBufferAt(0, vb, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setProgramConstantsFromVector(Context3DProgramType.VERTEX, 0, mat, 4);
            ctx.setProgramConstantsFromVector(Context3DProgramType.VERTEX, 4, inp, 1);
            ctx.drawTriangles(ib);
            ctx.drawToBitmapData(bd);
            prog.dispose();
            return hex(bd.getPixel(128, 128));
        }
    }
}
