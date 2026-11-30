## Testing

### Requirements

- [Pytest-workflow](https://github.com/LUMC/pytest-workflow)
- Cromwell (to run workflows)

<br>

### Run tests

```bash
pytest \
	--keep-workflow-wd \
	--verbose \
	--git-aware \
	--basetemp=/path/to/anotherDir/ \
	tests/
```

WARN: For test to work, you need to:

* Replace `PYTEST_BASETEMP` placeholders by '--basetemp' you provied in `tests/jsons/smalltest_inputs.json`
* Replace `PYTEST_BASETEMP` placeholders by '--basetemp' you provied in `tests/test_quality.yaml`
* `REPLACE_TESTDATA` placeholders by `/path/to/tests_dataset` cloned repo


Due to `--keep-workflow-wd` option, dirs `Name_of_my_test` present at `--basetemp` path (created by `pytest-workflow`) must be be deleted *manually* afterwards
