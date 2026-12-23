package {
	import flash.display.Sprite;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;

	// checks TextField properties and traces them
	[SWF(width="550", height="400", frameRate="24", backgroundColor="#FFFFFF")]
	public class TextFields extends Sprite {
		public function TextFields() {
			var title:TextField = new TextField();
			title.autoSize = TextFieldAutoSize.LEFT;
			title.defaultTextFormat = new TextFormat("_sans", 28, 0x1E88E5, true);
			title.text = "Text field test";
			title.x = 20;
			title.y = 20;
			addChild(title);
			trace("title: " + title.text + " length " + title.length + " numLines " + title.numLines);

			var multi:TextField = new TextField();
			multi.multiline = true;
			multi.wordWrap = true;
			multi.border = true;
			multi.width = 300;
			multi.height = 120;
			multi.defaultTextFormat = new TextFormat("_sans", 16, 0x333333);
			multi.text = "First line\nSecond line with more words that should wrap onto another line";
			multi.x = 20;
			multi.y = 80;
			addChild(multi);
			trace("multi: numLines " + multi.numLines + " multiline " + multi.multiline + " wordWrap " + multi.wordWrap);

			multi.appendText("\nThird line");
			trace("after appendText: " + multi.text.split("\n").length + " parts, numLines " + multi.numLines);

			var input:TextField = new TextField();
			input.type = "input";
			input.border = true;
			input.width = 200;
			input.height = 30;
			input.text = "editable";
			input.x = 20;
			input.y = 220;
			addChild(input);
			trace("input: type " + input.type + " text " + input.text);
		}
	}
}
