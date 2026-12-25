# Task evals

`evals.json` holds small real tasks for the skills that are easy to get wrong. Each one comes from a
mistake a skill once caused or missed. They check the result, not whether the skill was picked.

To run one:

1. Copy the checkout named in `setup` (a clean official layout) into an empty folder.
2. Give an agent the skill folder and the `prompt`. Do not show it `expected_output` or `assertions`.
3. Check every assertion against the files and the final message. Each is true or false.

When you change a skill, run its evals before and after. Add an eval when a real project shows a new
mistake. Leave out project names and business details.
