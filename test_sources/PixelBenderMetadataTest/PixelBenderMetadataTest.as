package {
    import flash.display.Shader;
    import flash.display.ShaderData;
    import flash.display.ShaderInput;
    import flash.display.ShaderParameter;
    import flash.display.ShaderParameterType;
    import flash.display.ShaderPrecision;
    import flash.display.Sprite;
    import flash.utils.ByteArray;

    public class PixelBenderMetadataTest extends Sprite {
        [Embed(source="meta_test.pbj", mimeType="application/octet-stream")]
        private static const MetaPbj:Class;

        [Embed(source="alt_test.pbj", mimeType="application/octet-stream")]
        private static const AltPbj:Class;

        private function check(label:String, cond:Boolean, detail:String = ""):void {
            trace((cond ? "PASS " : "FAIL ") + label + (detail ? " (" + detail + ")" : ""));
        }

        private function arrStr(a:*):String {
            return (a is Array) ? "[" + (a as Array).join(",") + "]" : String(a);
        }

        public function PixelBenderMetadataTest() {
            var s:Shader = new Shader(new MetaPbj() as ByteArray);
            var d:ShaderData = s.data;

            // Kernel metadata
            check("name", d.name == "MetaTestKernel", String(d.name));
            check("vendor", d.vendor == "AwayFL", String(d.vendor));
            check("version", String(d.version) == "1", typeof(d.version) + ":" + d.version);
            check("description", d.description == "Metadata inspection test", String(d.description));
            trace("INFO namespace=" + d["namespace"] + " nameSpace=" + d["nameSpace"]);

            // Implicit params not exposed
            check("no _OutCoord", !("_OutCoord" in d));
            check("no dst", !("dst" in d));

            // Inputs
            var inA:ShaderInput = d.srcA as ShaderInput;
            var inB:ShaderInput = d.srcB as ShaderInput;
            check("srcA is ShaderInput", inA != null && inA.channels == 4 && inA.index == 0,
                inA ? (inA.channels + "," + inA.index) : "null");
            check("srcB is ShaderInput", inB != null && inB.channels == 3 && inB.index == 1,
                inB ? (inB.channels + "," + inB.index) : "null");

            // Parameters
            var pF:ShaderParameter = d.fVal as ShaderParameter;
            check("fVal meta", pF != null && pF.type == ShaderParameterType.FLOAT && pF.index == 0
                && pF.description == "float param"
                && arrStr(pF.defaultValue) == "[0.5]"
                && arrStr(pF.minValue) == "[0]"
                && arrStr(pF.maxValue) == "[1]",
                pF ? (pF.type + " idx=" + pF.index + " val=" + arrStr(pF.value) + " def=" + arrStr(pF.defaultValue)) : "null");
            trace("INFO fVal.value=" + arrStr(pF.value));

            var pV2:ShaderParameter = d.v2Val as ShaderParameter;
            check("v2Val meta", pV2 != null && pV2.type == ShaderParameterType.FLOAT2 && pV2.index == 1
                && arrStr(pV2.defaultValue) == "[1,2]",
                pV2 ? (pV2.type + " idx=" + pV2.index + " def=" + arrStr(pV2.defaultValue)) : "null");

            var pI:ShaderParameter = d.iVal as ShaderParameter;
            check("iVal meta", pI != null && pI.type == ShaderParameterType.INT && pI.index == 2
                && arrStr(pI.defaultValue) == "[7]" && arrStr(pI.minValue) == "[0]" && arrStr(pI.maxValue) == "[10]",
                pI ? (pI.type + " idx=" + pI.index + " def=" + arrStr(pI.defaultValue)) : "null");

            var pB:ShaderParameter = d.bVal as ShaderParameter;
            check("bVal meta", pB != null && pB.type == ShaderParameterType.BOOL && pB.index == 3,
                pB ? (pB.type + " idx=" + pB.index + " def=" + arrStr(pB.defaultValue)) : "null");
            trace("INFO bVal.defaultValue=" + arrStr(pB.defaultValue));

            var pM2:ShaderParameter = d.m2Val as ShaderParameter;
            check("m2Val meta", pM2 != null && pM2.type == ShaderParameterType.MATRIX2X2 && pM2.index == 4
                && arrStr(pM2.defaultValue) == "[1,0,0,1]",
                pM2 ? (pM2.type + " idx=" + pM2.index + " def=" + arrStr(pM2.defaultValue)) : "null");

            // precisionHint
            check("precisionHint default", s.precisionHint == ShaderPrecision.FULL, s.precisionHint);
            s.precisionHint = ShaderPrecision.FAST;
            check("precisionHint set FAST", s.precisionHint == ShaderPrecision.FAST, s.precisionHint);

            // byteCode reassignment
            s.byteCode = new AltPbj() as ByteArray;
            var d2:ShaderData = s.data;
            check("reassign data", d2 != d && d2.name == "AltKernel" && d2.vendor == "AltVendor"
                && !("fVal" in d2) && ("scale" in d2) && arrStr(d2.scale.defaultValue) == "[3.5]",
                d2.name + "/" + d2.vendor);

            trace("DONE");
        }
    }
}
