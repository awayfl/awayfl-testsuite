package {
    import flash.display.BitmapData;
    import flash.display.Sprite;
    import flash.display.Stage3D;
    import flash.display.StageAlign;
    import flash.display.StageQuality;
    import flash.display.StageScaleMode;
    import flash.display3D.Context3D;
    import flash.display3D.Context3DCompareMode;
    import flash.display3D.Context3DProgramType;
    import flash.display3D.Context3DStencilAction;
    import flash.display3D.Context3DTextureFormat;
    import flash.display3D.Context3DTriangleFace;
    import flash.display3D.Context3DVertexBufferFormat;
    import flash.display3D.IndexBuffer3D;
    import flash.display3D.Program3D;
    import flash.display3D.VertexBuffer3D;
    import flash.display3D.textures.Texture;
    import flash.events.Event;
    import flash.utils.ByteArray;
    import flash.utils.Endian;

    // Tests Starling Masks + FragmentFilter flow: stencil mask on backbuffer,
    // switch to RTT without depth/stencil, switch back to backbuffer, draw RTT masked by stencil.
    public class Stage3DStencilMaskFilterTest extends Sprite {
        private var ctx:Context3D;

        public function Stage3DStencilMaskFilterTest() {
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

        private function writeTex(ba:ByteArray, dstReg:uint, dstMask:uint, dstType:uint,
                                  uvReg:uint, uvType:uint, samplerReg:uint):void {
            ba.writeUnsignedInt(0x28); // tex
            ba.writeShort(dstReg);
            ba.writeByte(dstMask);
            ba.writeByte(dstType);
            ba.writeShort(uvReg);
            ba.writeByte(0);
            ba.writeByte(0xe4);
            ba.writeByte(uvType);
            ba.writeByte(0);
            ba.writeShort(0);
            ba.writeShort(samplerReg);
            ba.writeByte(0);
            ba.writeByte(0);
            ba.writeByte(5); // sampler
            ba.writeByte(0); // 2D
            ba.writeByte(0); // clamp, nearest, nomip
            ba.writeByte(0);
        }

        private function hex(c:uint):String {
            var s:String = (c & 0xffffff).toString(16);
            while (s.length < 6) s = "0" + s;
            return "0x" + s;
        }

        private function onContextCreated(e:Event):void {
            ctx = Stage3D(e.target).context3D;
            ctx.configureBackBuffer(256, 256, 0, true);
            ctx.setDepthTest(false, Context3DCompareMode.ALWAYS);

            // Full-screen quad (x, y, u, v)
            var fullVb:VertexBuffer3D = ctx.createVertexBuffer(4, 4);
            fullVb.uploadFromVector(new <Number>[
                -1,  1, 0, 0,
                 1,  1, 1, 0,
                 1, -1, 1, 1,
                -1, -1, 0, 1
            ], 0, 4);

            // Left-half mask quad (x in [-1, 0])
            var maskVb:VertexBuffer3D = ctx.createVertexBuffer(4, 4);
            maskVb.uploadFromVector(new <Number>[
                -1,  1, 0, 0,
                 0,  1, 1, 0,
                 0, -1, 1, 1,
                -1, -1, 0, 1
            ], 0, 4);

            var ib:IndexBuffer3D = ctx.createIndexBuffer(6);
            ib.uploadFromVector(new <uint>[0, 1, 2, 0, 2, 3], 0, 6);

            // Flat color shader: op = va0, oc = fc0
            var vsFlat:ByteArray = agalHeader(false);
            writeOp(vsFlat, 0x00, 0, 0x0f, 3, 0, 0xe4, 0);
            var fsFlat:ByteArray = agalHeader(true);
            writeOp(fsFlat, 0x00, 0, 0x0f, 3, 0, 0xe4, 1);
            var flatProg:Program3D = ctx.createProgram();
            flatProg.upload(vsFlat, fsFlat);

            // Textured shader: op = va0, v0 = va1, oc = tex(v0, fs0)
            var vsTex:ByteArray = agalHeader(false);
            writeOp(vsTex, 0x00, 0, 0x0f, 3, 0, 0xe4, 0);
            writeOp(vsTex, 0x00, 0, 0x0f, 4, 1, 0xe4, 0);
            var fsTex:ByteArray = agalHeader(true);
            writeTex(fsTex, 0, 0x0f, 3, 0, 4, 0);
            var texProg:Program3D = ctx.createProgram();
            texProg.upload(vsTex, fsTex);

            var rtt:Texture = ctx.createTexture(128, 128, Context3DTextureFormat.BGRA, true);

            // 1. Clear backbuffer (blue background, stencil = 0)
            ctx.clear(0, 0, 1, 1, 1, 0);

            // 2. Write left-half mask into stencil (0 -> 1)
            ctx.setColorMask(false, false, false, false);
            ctx.setStencilReferenceValue(0);
            ctx.setStencilActions(Context3DTriangleFace.FRONT_AND_BACK,
                Context3DCompareMode.EQUAL, Context3DStencilAction.INCREMENT_SATURATE);
            ctx.setProgram(flatProg);
            ctx.setVertexBufferAt(0, maskVb, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setVertexBufferAt(1, null);
            ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 0, new <Number>[1, 0, 0, 1]);
            ctx.drawTriangles(ib);
            ctx.setColorMask(true, true, true, true);

            // 3. Render green quad into RTT (no depth/stencil, like Starling FragmentFilter)
            ctx.setRenderToTexture(rtt, false);
            ctx.setStencilReferenceValue(0);
            ctx.setStencilActions(Context3DTriangleFace.FRONT_AND_BACK,
                Context3DCompareMode.ALWAYS, Context3DStencilAction.KEEP);
            ctx.clear(0, 0, 0, 0);
            ctx.setProgram(flatProg);
            ctx.setVertexBufferAt(0, fullVb, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 0, new <Number>[0, 1, 0, 1]);
            ctx.drawTriangles(ib);

            // 4. Return to backbuffer and draw RTT masked by stencil == 1
            ctx.setRenderToBackBuffer();
            ctx.setStencilReferenceValue(1);
            ctx.setStencilActions(Context3DTriangleFace.FRONT_AND_BACK,
                Context3DCompareMode.EQUAL, Context3DStencilAction.KEEP);
            ctx.setProgram(texProg);
            ctx.setTextureAt(0, rtt);
            ctx.setVertexBufferAt(0, fullVb, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setVertexBufferAt(1, fullVb, 2, Context3DVertexBufferFormat.FLOAT_2);
            ctx.drawTriangles(ib);

            var bd:BitmapData = new BitmapData(256, 256, false, 0);
            ctx.drawToBitmapData(bd);
            trace("masked inside=" + hex(bd.getPixel(64, 128)));
            trace("masked outside=" + hex(bd.getPixel(192, 128)));

            // 5. Erase mask (1 -> 0) and draw red where stencil == 0
            ctx.setTextureAt(0, null);
            ctx.setVertexBufferAt(1, null);
            ctx.setColorMask(false, false, false, false);
            ctx.setStencilReferenceValue(1);
            ctx.setStencilActions(Context3DTriangleFace.FRONT_AND_BACK,
                Context3DCompareMode.EQUAL, Context3DStencilAction.DECREMENT_SATURATE);
            ctx.setProgram(flatProg);
            ctx.setVertexBufferAt(0, maskVb, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.drawTriangles(ib);

            ctx.setColorMask(true, true, true, true);
            ctx.setStencilReferenceValue(0);
            ctx.setStencilActions(Context3DTriangleFace.FRONT_AND_BACK,
                Context3DCompareMode.EQUAL, Context3DStencilAction.KEEP);
            ctx.setVertexBufferAt(0, fullVb, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 0, new <Number>[1, 0, 0, 1]);
            ctx.drawTriangles(ib);

            ctx.drawToBitmapData(bd);
            trace("afterErase left=" + hex(bd.getPixel(64, 128)) + " right=" + hex(bd.getPixel(192, 128)));
            trace("DONE");
        }
    }
}
