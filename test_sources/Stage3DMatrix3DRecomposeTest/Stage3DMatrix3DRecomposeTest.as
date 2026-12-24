package {
    import flash.display.Sprite;
    import flash.geom.Matrix3D;
    import flash.geom.Orientation3D;
    import flash.geom.Vector3D;

    // Matrix3D.recompose across eulerAngles, axisAngle, quaternion and invalid input.
    public class Stage3DMatrix3DRecomposeTest extends Sprite {
        public function Stage3DMatrix3DRecomposeTest() {
            var t:Vector3D = new Vector3D(5, 6, 7);
            var sc:Vector3D = new Vector3D(2, 3, 4);

            var cEuler:Vector.<Vector3D> = new <Vector3D>[t, new Vector3D(0.5, 0.7, 0.9), sc];
            var m1:Matrix3D = new Matrix3D();
            var ok1:Boolean = m1.recompose(cEuler, Orientation3D.EULER_ANGLES);
            trace("euler ok=" + ok1 + " " + fmt(m1.rawData));

            var cAxis:Vector.<Vector3D> = new <Vector3D>[t, new Vector3D(0, 1, 0, Math.PI / 2), sc];
            var m2:Matrix3D = new Matrix3D();
            var ok2:Boolean = m2.recompose(cAxis, Orientation3D.AXIS_ANGLE);
            trace("axis ok=" + ok2 + " " + fmt(m2.rawData));

            var s45:Number = Math.sin(Math.PI / 4);
            var c45:Number = Math.cos(Math.PI / 4);
            var cQuat:Vector.<Vector3D> = new <Vector3D>[t, new Vector3D(0, s45, 0, c45), sc];
            var m3:Matrix3D = new Matrix3D();
            var ok3:Boolean = m3.recompose(cQuat, Orientation3D.QUATERNION);
            trace("quat ok=" + ok3 + " " + fmt(m3.rawData));

            var shortVec:Vector.<Vector3D> = new <Vector3D>[t, new Vector3D()];
            var m4:Matrix3D = new Matrix3D();
            trace("short ok=" + m4.recompose(shortVec));
            trace("DONE");
        }

        private function fmt(v:Vector.<Number>):String {
            var a:Array = [];
            for (var i:int = 0; i < v.length; i++) {
                var n:Number = Math.round(v[i] * 1000) / 1000;
                if (n == 0) n = 0;
                a.push(n);
            }
            return a.join(",");
        }
    }
}
