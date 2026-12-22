const fs = require('fs');
const path = require('path');
const PNG = require('pngjs').PNG;
const pixelmatch = require('pixelmatch');

//todo: this will not work when using testsuite in another project:
const TestConfig = require('../viewer.config.json');

function loadTestResults(testData) {

	var targetPath = path.join(testData.targetPath, "testData.json");
	if (!fs.existsSync(targetPath)) {
		expect(false).toBeTruthy();
		return;
	}
	let rawdata = fs.readFileSync(targetPath);
	testData.testData = JSON.parse(rawdata);
}
function isEndMessage(message) {
	if (message.type().toUpperCase() != "LOG") {
		return false;
	}
	const text = message.text();
	// if browser outputs "AWAYFLTEST END", the test is done
	return text == "AWAYFLTEST END" ||
		text == "%cAVM1 trace: %c AWAYFLTEST END  color: #054996 background: #eee; color: #054996";
}
let runTestsOnFolder = function (parentPath, folderName) {

	let recordetDataPath = "";
	let folderPath = parentPath;
	if (folderName) {
		recordetDataPath = path.join(parentPath, folderName, "recordetData.json");
		folderPath = path.join(parentPath, folderName);
	}
	else {
		recordetDataPath = path.join(parentPath, "recordetData.json");
	}

	if (fs.existsSync(recordetDataPath)) {
		// "recordetData.json" found. we run the test:

		let testData = {
			targetPath: folderPath
		};
		let rawdata = fs.readFileSync(recordetDataPath);
		testData.recordedData = JSON.parse(rawdata);
		//console.log("testData", testData);
		describe(path.join(parentPath, folderName), () => {
			test("run swf and compare output", async () => {
				expect(testData.recordedData.url != null).toBeTruthy();
				expect(testData.recordedData.swf != null).toBeTruthy();
				expect(testData.recordedData.test != null).toBeTruthy();
				let url=`http://localhost:${TestConfig.jestPath}${testData.recordedData.url}.html?swf=${testData.recordedData.swf}&test=${testData.recordedData.test}&port=${TestConfig.port}`;
				// listen before loading, so fast tests can not finish unseen
				let onMessage;
				const finished = new Promise((done) => {
					onMessage = (message) => {
						if (isEndMessage(message)) {
							done();
						}
					};
					page.on('console', onMessage);
				});
				try {
					await page.goto(url);
					await finished;
				} finally {
					page.off('console', onMessage);
				}

				loadTestResults(testData);
				expect(testData.testData).toMatchObject({ result: "success" });
			});

		});
	}
	else {
		// no "recordetData.json" found. we iterate the folder and keep looking
		//console.log("parentPath", parentPath);
		let files = fs.readdirSync(folderPath);
		for (let i = 0; i < files.length; i++) {
			let dirPath = path.join(folderPath, files[i]);
			if (fs.lstatSync(dirPath).isDirectory()) {
				runTestsOnFolder(folderPath, files[i]);
			}
		}
	}
}

module.exports = runTestsOnFolder;
