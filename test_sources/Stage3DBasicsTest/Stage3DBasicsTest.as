package {
    import flash.display.BitmapData;
    import flash.display.Sprite;
    import flash.display.Stage3D;
    import flash.display.StageAlign;
    import flash.display.StageQuality;
    import flash.display.StageScaleMode;
    import flash.display3D.Context3D;
    import flash.display3D.Context3DProfile;
    import flash.display3D.Context3DProgramType;
    import flash.display3D.Context3DTextureFormat;
    import flash.display3D.Context3DVertexBufferFormat;
    import flash.display3D.IndexBuffer3D;
    import flash.display3D.Program3D;
    import flash.display3D.VertexBuffer3D;
    import flash.display3D.textures.RectangleTexture;
    import flash.display3D.textures.Texture;
    import flash.events.Event;
    import flash.geom.Rectangle;
    import flash.utils.ByteArray;
    import flash.utils.Endian;

    public class Stage3DBasicsTest extends Sprite {
        private var s3d:Stage3D;
        private var ctx:Context3D;

        public function Stage3DBasicsTest() {
            stage.scaleMode = StageScaleMode.NO_SCALE;
            stage.align = StageAlign.TOP_LEFT;
            stage.quality = StageQuality.LOW;

            trace("stage3Ds len=" + stage.stage3Ds.length + " fixed=" + stage.stage3Ds.fixed);
            s3d = stage.stage3Ds[0];
            trace("s3d init x=" + s3d.x + " y=" + s3d.y + " visible=" + s3d.visible);
            s3d.x = 4;
            s3d.y = 8;
            trace("s3d moved x=" + s3d.x + " y=" + s3d.y);
            s3d.x = 0;
            s3d.y = 0;

            s3d.addEventListener(Event.CONTEXT3D_CREATE, onContextCreated);
            s3d.requestContext3D("auto", Context3DProfile.BASELINE);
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
                                 s2Reg:uint = 0, s2Swiz:uint = 0, s2Type:uint = 0, s2Flags:uint = 0):void {
            ba.writeUnsignedInt(op);
            // dst (32 bits): reg(16), mask(8), type(8)
            ba.writeShort(dstReg);
            ba.writeByte(dstMask);
            ba.writeByte(dstType);
            // src1 (64 bits)
            ba.writeShort(s1Reg);
            ba.writeByte(0);
            ba.writeByte(s1Swiz);
            ba.writeByte(s1Type);
            ba.writeByte(0);
            ba.writeShort(0);
            // src2 (64 bits)
            ba.writeShort(s2Reg);
            ba.writeByte(0);
            ba.writeByte(s2Swiz);
            ba.writeByte(s2Type);
            ba.writeByte(0);
            ba.writeShort(s2Flags);
        }

        private function writeTexOp(ba:ByteArray, dstReg:uint, dstMask:uint, dstType:uint,
                                    uvReg:uint, uvType:uint, samplerIdx:uint):void {
            ba.writeUnsignedInt(0x28); // tex
            ba.writeShort(dstReg);
            ba.writeByte(dstMask);
            ba.writeByte(dstType);
            // src1: uv
            ba.writeShort(uvReg);
            ba.writeByte(0);
            ba.writeByte(0xe4); // xyzw
            ba.writeByte(uvType);
            ba.writeByte(0);
            ba.writeShort(0);
            // src2: sampler (type=5, dim=0 (2d), wrap=0 (clamp), filter=0 (nearest), mip=0 (none))
            ba.writeShort(samplerIdx);
            ba.writeShort(0);
            ba.writeByte(5);
            ba.writeByte(0);
            ba.writeByte(0);
            ba.writeByte(0);
        }

        private function hex(c:uint):String {
            var s:String = (c & 0xffffff).toString(16);
            while (s.length < 6) s = "0" + s;
            return "0x" + s;
        }

        private function onContextCreated(e:Event):void {
            ctx = s3d.context3D;
            trace("ctx created=" + (ctx != null));
            ctx.configureBackBuffer(256, 256, 0, true);
            trace("bb=" + ctx.backBufferWidth + "x" + ctx.backBufferHeight);

            // 1. Solid color program: mov op, va0; mov oc, fc0
            var vsColor:ByteArray = agalHeader(false);
            writeOp(vsColor, 0x00, 0, 0x0f, 3, 0, 0xe4, 0); // mov op, va0
            var fsColor:ByteArray = agalHeader(true);
            writeOp(fsColor, 0x00, 0, 0x0f, 3, 0, 0xe4, 1); // mov oc, fc0
            var progColor:Program3D = ctx.createProgram();
            progColor.upload(vsColor, fsColor);

            // Full-screen quad & center quad
            var vb:VertexBuffer3D = ctx.createVertexBuffer(4, 4);
            vb.uploadFromVector(new <Number>[
                -0.5,  0.5, 0, 0,
                 0.5,  0.5, 1, 0,
                 0.5, -0.5, 1, 1,
                -0.5, -0.5, 0, 1
            ], 0, 4);
            var ib:IndexBuffer3D = ctx.createIndexBuffer(6);
            ib.uploadFromVector(new <uint>[0, 1, 2, 0, 2, 3], 0, 6);

            // Test clear + colored quad + drawToBitmapData
            ctx.clear(0, 1, 0, 1); // green bg
            ctx.setProgram(progColor);
            ctx.setVertexBufferAt(0, vb, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 0, new <Number>[1, 0, 0, 1]);
            ctx.drawTriangles(ib);

            var bd:BitmapData = new BitmapData(256, 256, false, 0);
            ctx.drawToBitmapData(bd);
            trace("quad corner=" + hex(bd.getPixel(10, 10)) + " center=" + hex(bd.getPixel(128, 128)));

            // 2. Scissor rectangle test (clear ignores scissor; drawTriangles respects scissor)
            ctx.clear(1, 0, 0, 1);
            ctx.setScissorRectangle(new Rectangle(80, 80, 96, 96));
            ctx.clear(0, 0, 1, 1);
            ctx.drawToBitmapData(bd);
            trace("scissorClear out=" + hex(bd.getPixel(10, 10)) + " in=" + hex(bd.getPixel(128, 128)));
            ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 0, new <Number>[1, 0, 0, 1]);
            ctx.drawTriangles(ib);
            ctx.setScissorRectangle(null);
            ctx.drawToBitmapData(bd);
            trace("scissorDraw out=" + hex(bd.getPixel(70, 70)) + " in=" + hex(bd.getPixel(128, 128)));

            // 3. Textured quad program: mov op, va0; mov v0, va1; tex oc, v0, fs0
            var vsTex:ByteArray = agalHeader(false);
            writeOp(vsTex, 0x00, 0, 0x0f, 3, 0, 0xe4, 0); // mov op, va0
            writeOp(vsTex, 0x00, 0, 0x0f, 4, 1, 0xe4, 0); // mov v0, va1
            var fsTex:ByteArray = agalHeader(true);
            writeTexOp(fsTex, 0, 0x0f, 3, 0, 4, 0);        // tex oc, v0, fs0
            var progTex:Program3D = ctx.createProgram();
            progTex.upload(vsTex, fsTex);

            var texBd:BitmapData = new BitmapData(64, 64, true, 0xff0000ff);
            texBd.fillRect(new Rectangle(0, 0, 64, 32), 0xffffff00); // top yellow, bottom blue
            var tex:Texture = ctx.createTexture(64, 64, Context3DTextureFormat.BGRA, false);
            tex.uploadFromBitmapData(texBd, 0);

            var vbFull:VertexBuffer3D = ctx.createVertexBuffer(4, 4);
            vbFull.uploadFromVector(new <Number>[
                -1,  1, 0, 0,
                 1,  1, 1, 0,
                 1, -1, 1, 1,
                -1, -1, 0, 1
            ], 0, 4);

            ctx.clear(0, 0, 0, 1);
            ctx.setProgram(progTex);
            ctx.setVertexBufferAt(0, vbFull, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setVertexBufferAt(1, vbFull, 2, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setTextureAt(0, tex);
            ctx.drawTriangles(ib);
            ctx.drawToBitmapData(bd);
            trace("tex top=" + hex(bd.getPixel(128, 32)) + " bot=" + hex(bd.getPixel(128, 224)));

            // 4. RectangleTexture test
            var rBd:BitmapData = new BitmapData(40, 30, true, 0xff00ffff); // cyan
            var rTex:RectangleTexture = ctx.createRectangleTexture(40, 30, Context3DTextureFormat.BGRA, false);
            rTex.uploadFromBitmapData(rBd);
            ctx.clear(0, 0, 0, 1);
            ctx.setTextureAt(0, rTex);
            ctx.drawTriangles(ib);
            ctx.drawToBitmapData(bd);
            trace("rectTex=" + hex(bd.getPixel(128, 128)));

            // 5. Render-to-texture (RTT) Y-orientation test
            var rtt:Texture = ctx.createTexture(64, 64, Context3DTextureFormat.BGRA, true);
            var vbTopHalf:VertexBuffer3D = ctx.createVertexBuffer(4, 4);
            vbTopHalf.uploadFromVector(new <Number>[
                -1, 1, 0, 0,
                 1, 1, 1, 0,
                 1, 0, 1, 1,
                -1, 0, 0, 1
            ], 0, 4);
            ctx.setRenderToTexture(rtt, false);
            ctx.clear(0, 0, 1, 1); // blue bottom
            ctx.setTextureAt(0, null);
            ctx.setVertexBufferAt(1, null);
            ctx.setProgram(progColor);
            ctx.setVertexBufferAt(0, vbTopHalf, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 0, new <Number>[1, 0, 0, 1]); // red top
            ctx.drawTriangles(ib);

            ctx.setRenderToBackBuffer();
            ctx.clear(0, 0, 0, 1);
            ctx.setProgram(progTex);
            ctx.setVertexBufferAt(0, vbFull, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setVertexBufferAt(1, vbFull, 2, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setTextureAt(0, rtt);
            ctx.drawTriangles(ib);
            ctx.drawToBitmapData(bd);
            trace("rtt top=" + hex(bd.getPixel(128, 32)) + " bot=" + hex(bd.getPixel(128, 224)));

            ctx.present();
            vb.dispose();
            vbFull.dispose();
            vbTopHalf.dispose();
            ib.dispose();
            tex.dispose();
            rTex.dispose();
            rtt.dispose();
            progColor.dispose();
            progTex.dispose();
            s3d.removeEventListener(Event.CONTEXT3D_CREATE, onContextCreated);
            ctx.dispose(false);
            trace("DONE");
        }
    }
}
