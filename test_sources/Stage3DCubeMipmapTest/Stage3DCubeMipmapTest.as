package {
    import flash.display.BitmapData;
    import flash.display.Sprite;
    import flash.display.Stage3D;
    import flash.display3D.Context3D;
    import flash.display3D.Context3DTextureFormat;
    import flash.display3D.Context3DVertexBufferFormat;
    import flash.display3D.IndexBuffer3D;
    import flash.display3D.Program3D;
    import flash.display3D.VertexBuffer3D;
    import flash.display3D.textures.CubeTexture;
    import flash.display3D.textures.Texture;
    import flash.events.Event;
    import flash.utils.ByteArray;
    import flash.utils.Endian;
    import com.adobe.utils.AGALMiniAssembler;

    // RealTimeEnvMap: Away3D uploads black dummy mipmaps to render cube textures.
    public class Stage3DCubeMipmapTest extends Sprite {
        private var ctx:Context3D;
        private var ib:IndexBuffer3D;

        public function Stage3DCubeMipmapTest() {
            var s3d:Stage3D = stage.stage3Ds[0];
            s3d.addEventListener(Event.CONTEXT3D_CREATE, onContextCreated);
            s3d.requestContext3D();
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
        // tex ft0, v0, fs0 <cube, linear, clamp, mip>
        private function texCube(ba:ByteArray, mipLinear:Boolean, bias:int):void {
            ba.writeUnsignedInt(0x28);
            ba.writeShort(0); ba.writeByte(0x0f); ba.writeByte(2);
            ba.writeShort(0); ba.writeByte(0); ba.writeByte(0xe4); ba.writeByte(4); ba.writeByte(0); ba.writeShort(0);
            ba.writeShort(0); ba.writeByte(bias); ba.writeByte(0); ba.writeByte(5); ba.writeByte(1 | (1 << 4)); ba.writeByte(0); ba.writeByte(mipLinear ? 2 : 0);
        }
        private function hex(c:uint):String { var s:String = (c & 0xffffff).toString(16); while (s.length < 6) s = "0" + s; return "0x" + s; }

        private function onContextCreated(e:Event):void {
            ctx = Stage3D(e.target).context3D;
            ctx.configureBackBuffer(256, 256, 0, true);
            // 6 strips: pos xyzw, cube direction xyz
            var dirs:Array = [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]];
            var data:Array = [];
            for (var i:int = 0; i < 6; i++) {
                var x0:Number = -1 + i / 3, x1:Number = -1 + (i + 1) / 3;
                var d:Array = dirs[i];
                // direction changes across the strip so mip level > 0
                var t:Array = (d[0] != 0) ? [0, 1, 0] : [1, 0, 0];
                var u:Array = (d[2] != 0) ? [0, 1, 0] : [0, 0, 1];
                var k:Number = 6;
                data.push(x0, 1, 0, 1, d[0] - k * t[0] + k * u[0], d[1] - k * t[1] + k * u[1], d[2] - k * t[2] + k * u[2],
                          x1, 1, 0, 1, d[0] + k * t[0] + k * u[0], d[1] + k * t[1] + k * u[1], d[2] + k * t[2] + k * u[2],
                          x1, -1, 0, 1, d[0] + k * t[0] - k * u[0], d[1] + k * t[1] - k * u[1], d[2] + k * t[2] - k * u[2],
                          x0, -1, 0, 1, d[0] - k * t[0] - k * u[0], d[1] - k * t[1] - k * u[1], d[2] - k * t[2] - k * u[2]);
            }
            var vb:VertexBuffer3D = ctx.createVertexBuffer(24, 7);
            vb.uploadFromVector(Vector.<Number>(data), 0, 24);
            var idx:Array = [];
            for (i = 0; i < 6; i++) { var b:int = i * 4; idx.push(b, b + 1, b + 2, b, b + 2, b + 3); }
            ib = ctx.createIndexBuffer(36);
            ib.uploadFromVector(Vector.<uint>(idx), 0, 36);

            var va:AGALMiniAssembler = new AGALMiniAssembler();
            va.assemble("vertex", "mov op, va0\nmov v0, va1");
            var fa:AGALMiniAssembler = new AGALMiniAssembler();
            fa.assemble("fragment", "tex ft0, v0, fs0 <cube,linear,clamp,miplinear,>\nmov oc, ft0");
            var pMip:Program3D = ctx.createProgram();
            pMip.upload(va.agalcode, fa.agalcode);
            var fn:AGALMiniAssembler = new AGALMiniAssembler();
            fn.assemble("fragment", "tex ft0, v0, fs0 <cube,linear,clamp,nomip>\nmov oc, ft0");
            var pNo:Program3D = ctx.createProgram();
            pNo.upload(va.agalcode, fn.agalcode);

            var cube:CubeTexture = ctx.createCubeTexture(64, Context3DTextureFormat.BGRA, true);
            var black:BitmapData = new BitmapData(32, 32, false, 0x000000);
            for (var side:int = 0; side < 6; side++) {
                var s:int = 32;
                for (var mip:int = 1; s >= 1; mip++) {
                    cube.uploadFromBitmapData(new BitmapData(s, s, false, 0x000000), side, mip);
                    s >>= 1;
                }
            }
            for (side = 0; side < 6; side++) cube.uploadFromBitmapData(new BitmapData(64, 64, false, 0x0000ff), side, 0);
            ctx.setRenderToBackBuffer();
            show("cube uploaded blue mip", pMip, vb, cube);
            show("cube uploaded blue nomip", pNo, vb, cube);
            for (side = 0; side < 6; side++) {
                ctx.setRenderToTexture(cube, false, 0, side);
                ctx.clear(1, 0, 0, 1);
            }
            ctx.setRenderToBackBuffer();
            show("cube mip", pMip, vb, cube);
            show("cube nomip", pNo, vb, cube);

            // 2D render texture with black dummy mipmaps
            var rt:Texture = ctx.createTexture(64, 64, Context3DTextureFormat.BGRA, true);
            s = 32;
            for (mip = 1; s >= 1; mip++) { rt.uploadFromBitmapData(new BitmapData(s, s, false, 0x000000), mip); s >>= 1; }
            ctx.setRenderToTexture(rt, false);
            ctx.clear(0, 1, 0, 1);
            ctx.setRenderToBackBuffer();
            var vb2:VertexBuffer3D = ctx.createVertexBuffer(4, 4);
            vb2.uploadFromVector(new <Number>[-1, 1, 0, 0,  1, 1, 1, 0,  1, -1, 1, 1,  -1, -1, 0, 1], 0, 4);
            var ib2:IndexBuffer3D = ctx.createIndexBuffer(6);
            ib2.uploadFromVector(new <uint>[0, 1, 2, 0, 2, 3], 0, 6);
            var f2:AGALMiniAssembler = new AGALMiniAssembler();
            f2.assemble("fragment", "tex ft0, v0, fs0 <2d,linear,clamp,miplinear,>\nmov oc, ft0");
            var p2:Program3D = ctx.createProgram();
            p2.upload(va.agalcode, f2.agalcode);
            ctx.clear(0, 0, 0, 1);
            ctx.setProgram(p2);
            ctx.setVertexBufferAt(0, vb2, 0, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setVertexBufferAt(1, vb2, 2, Context3DVertexBufferFormat.FLOAT_2);
            ctx.setTextureAt(0, rt);
            ctx.drawTriangles(ib2);
            var bd:BitmapData = new BitmapData(256, 256, false, 0);
            ctx.drawToBitmapData(bd);
            trace("2d mip=" + hex(bd.getPixel(128, 128)));
            trace("DONE");
        }

        private function show(label:String, p:Program3D, vb:VertexBuffer3D, cube:CubeTexture):void {
            ctx.clear(0, 0, 0, 1);
            ctx.setProgram(p);
            ctx.setVertexBufferAt(0, vb, 0, Context3DVertexBufferFormat.FLOAT_4);
            ctx.setVertexBufferAt(1, vb, 4, Context3DVertexBufferFormat.FLOAT_3);
            ctx.setTextureAt(0, cube);
            ctx.drawTriangles(ib);
            var bd:BitmapData = new BitmapData(256, 256, false, 0);
            ctx.drawToBitmapData(bd);
            var out:String = "";
            for (var i:int = 0; i < 6; i++) out += " " + hex(bd.getPixel(21 + i * 42, 128));
            trace(label + "=" + out);
        }
    }
}
