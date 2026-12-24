package {
    import flash.display.Sprite;
    import flash.geom.Matrix3D;

    // Matrix3D.transformVectors writes in place without appending to vout.
    public class Stage3DMatrix3DTransformVectorsTest extends Sprite {
        public function Stage3DMatrix3DTransformVectorsTest() {
            var m:Matrix3D = new Matrix3D();
            m.appendScale(2, 3, 4);
            m.appendTranslation(10, 20, 30);

            var vin:Vector.<Number> = new <Number>[1, 2, 3,  4, 5, 6];
            var vout:Vector.<Number> = new Vector.<Number>(6);
            m.transformVectors(vin, vout);
            trace("prealloc len=" + vout.length + " vals=" + fmt(vout));

            var vout2:Vector.<Number> = new <Number>[9, 9, 9, 9, 9, 9, 99];
            m.transformVectors(vin, vout2);
            trace("existing len=" + vout2.length + " vals=" + fmt(vout2));

            var vout3:Vector.<Number> = new Vector.<Number>();
            m.transformVectors(vin, vout3);
            trace("empty len=" + vout3.length + " vals=" + fmt(vout3));
            trace("DONE");
        }

        private function fmt(v:Vector.<Number>):String {
            var a:Array = [];
            for (var i:int = 0; i < v.length; i++) a.push(Math.round(v[i] * 1000) / 1000);
            return a.join(",");
        }
    }
}
