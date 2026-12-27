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
    import flash.geom.Matrix3D;
    import flash.geom.Orientation3D;
    import flash.geom.Vector3D;
    import flash.utils.ByteArray;
    import flash.utils.Endian;

    // Tests Away3D ParticleBillboardNode's in-place m33 billboard rotation and
    // verifies a square particle quad projects with 1:1 aspect ratio across camera angles.
    public class Stage3DBillboardParticleTest extends Sprite {
        private var ctx:Context3D;

        public function Stage3DBillboardParticleTest() {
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

        private function makePerspective(fovDeg:Number, aspect:Number, near:Number, far:Number):Matrix3D {
            var yScale:Number = 1.0 / Math.tan((fovDeg * Math.PI / 180.0) * 0.5);
            var xScale:Number = yScale / aspect;
            var raw:Vector.<Number> = new <Number>[
                xScale, 0, 0, 0,
                0, yScale, 0, 0,
                0, 0, far / (far - near), 1,
                0, 0, -(near * far) / (far - near), 0
            ];
            return new Matrix3D(raw);
        }

        private function makeCameraTransform(panDeg:Number, tiltDeg:Number, dist:Number):Matrix3D {
            var pan:Number = panDeg * Math.PI / 180.0;
            var tilt:Number = tiltDeg * Math.PI / 180.0;
            var camPos:Vector3D = new Vector3D(
                dist * Math.sin(pan) * Math.cos(tilt),
                dist * Math.sin(tilt),
                -dist * Math.cos(pan) * Math.cos(tilt)
            );
            var zAxis:Vector3D = new Vector3D(-camPos.x, -camPos.y, -camPos.z);
            zAxis.normalize();
            var up:Vector3D = new Vector3D(0, 1, 0);
            var xAxis:Vector3D = up.crossProduct(zAxis);
            xAxis.normalize();
            var yAxis:Vector3D = zAxis.crossProduct(xAxis);
            yAxis.normalize();
            var raw:Vector.<Number> = new <Number>[
                xAxis.x, xAxis.y, xAxis.z, 0,
                yAxis.x, yAxis.y, yAxis.z, 0,
                zAxis.x, zAxis.y, zAxis.z, 0,
                camPos.x, camPos.y, camPos.z, 1
            ];
            return new Matrix3D(raw);
        }

        private function measureCase(name:String, panDeg:Number, tiltDeg:Number,
                                     ib:IndexBuffer3D, proj:Matrix3D, bd:BitmapData):void {
            var camMat:Matrix3D = makeCameraTransform(panDeg, tiltDeg, 100);
            var invCam:Matrix3D = camMat.clone();
            invCam.invert();

            // Away3D ParticleBillboardState: decompose(model * invCam, AXIS_ANGLE) then appendRotation(-angle, axis)
            var bb:Matrix3D = invCam.clone();
            var comps:Vector.<Vector3D> = bb.decompose(Orientation3D.AXIS_ANGLE);
            bb.identity();
            bb.appendRotation(-comps[1].w * (180.0 / Math.PI), comps[1]);

            var viewProj:Matrix3D = invCam.clone();
            viewProj.append(proj);

            ctx.clear(0, 0, 0, 1);
            ctx.setProgramConstantsFromMatrix(Context3DProgramType.VERTEX, 0, viewProj, true);
            ctx.setProgramConstantsFromMatrix(Context3DProgramType.VERTEX, 4, bb, true);
            ctx.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 0, new <Number>[1, 1, 1, 1], 1);
            ctx.drawTriangles(ib);
            ctx.drawToBitmapData(bd);

            var minX:int = 256, maxX:int = -1, minY:int = 256, maxY:int = -1;
            for (var y:int = 0; y < 256; y++) {
                for (var x:int = 0; x < 256; x++) {
                    if ((bd.getPixel(x, y) & 0xffffff) > 0x808080) {
                        if (x < minX) minX = x;
                        if (x > maxX) maxX = x;
                        if (y < minY) minY = y;
                        if (y > maxY) maxY = y;
                    }
                }
            }
            var w:int = maxX >= minX ? (maxX - minX + 1) : 0;
            var h:int = maxY >= minY ? (maxY - minY + 1) : 0;
            var aspectOk:Boolean = (w >= 80 && w <= 96 && h >= 80 && h <= 96 && Math.abs(w - h) <= 2);
            var centerWhite:Boolean = (bd.getPixel(128, 128) & 0xffffff) == 0xffffff;
            trace(name + " aspectOk=" + aspectOk + " center=" + centerWhite + " diff=" + (Math.abs(w - h) <= 2));
        }

        private function onContextCreated(e:Event):void {
            ctx = Stage3D(e.target).context3D;
            ctx.configureBackBuffer(256, 256, 0, true);

            // Square quad in XY plane (-20..+20, z=0), matching Away3D PlaneGeometry(w, h, 1, 1, false)
            var vb:VertexBuffer3D = ctx.createVertexBuffer(4, 3);
            vb.uploadFromVector(new <Number>[
                -20,  20, 0,
                 20,  20, 0,
                 20, -20, 0,
                -20, -20, 0
            ], 0, 4);
            var ib:IndexBuffer3D = ctx.createIndexBuffer(6);
            ib.uploadFromVector(new <uint>[0, 1, 2, 0, 2, 3], 0, 6);

            // Vertex shader matching ParticleBillboardNode:
            //   mov vt0, va0
            //   m33 vt0.xyz, vt0.xyz, vc4
            //   m44 op, vt0, vc0
            var vs:ByteArray = agalHeader(false);
            writeOp(vs, 0x00, 0, 0x0f, 2, 0, 0xe4, 0);             // mov vt0, va0
            writeOp(vs, 0x17, 0, 0x07, 2, 0, 0xe4, 2, 4, 0xe4, 1); // m33 vt0.xyz, vt0, vc4
            writeOp(vs, 0x18, 0, 0x0f, 3, 0, 0xe4, 2, 0, 0xe4, 1); // m44 op, vt0, vc0

            var fs:ByteArray = agalHeader(true);
            writeOp(fs, 0x00, 0, 0x0f, 3, 0, 0xe4, 1);             // mov oc, fc0

            var prog:Program3D = ctx.createProgram();
            prog.upload(vs, fs);
            ctx.setProgram(prog);
            ctx.setVertexBufferAt(0, vb, 0, Context3DVertexBufferFormat.FLOAT_3);

            var proj:Matrix3D = makePerspective(60, 1.0, 1, 1000);
            var bd:BitmapData = new BitmapData(256, 256, false, 0);

            measureCase("pan45_tilt20", 45, 20, ib, proj, bd);
            measureCase("pan30_tilt50", 30, 50, ib, proj, bd);
            measureCase("pan120_tilt35", 120, 35, ib, proj, bd);

            prog.dispose();
            trace("DONE");
        }
    }
}
