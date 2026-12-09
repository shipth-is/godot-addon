# Thoughts on current mock

- I've tested the mock (v2) a lot on the editor ui and on headless both on linux and windows
- I would change the export code to execute in a worker thread, because then we can pretty much reused the same code in both a blocking way and a non blocking wait by just calling an extra method on the blocking mode to "wait thread"
- personally I think it would make the addon feel more official if we used the same UI as the stock export options we could block interaction with the editor by using a popup window, and only allowing the user to interact with the cancel button, which in my opinion should just close the window and print to console: "you can follow the build here (link)" while printing stuff to the output console if not canceled
- I'm not a fan when addons take space on the UI on places that I judge as a dumb user, they shouldn't be, like, if I install shipthis, I feel as a dumb user that I should only see it on exporting contexts (or the tool script to login and what not)
- it's good from a user perspective also because if I could get full access of the project while the build is in progress I'd be kinda confused of what change actually was sent to shipthis to build
- not to mention that I feel like godot users are used to the editor being kind of inaccessible during editor build time

## Can the command-line export do real network work?

Yes, but it needs to be blocking to be reliable.

## what would I do with the old lib code that uses await?

We could just rewrite to be sync running in the thread, I think it's gonna be not that hard.

## what I'd change about the phases in the brief is:

- I'd make the publishing to Asset Store automatically via github actions
- the rest seems like a solid plan
