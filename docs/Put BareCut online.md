# Put BareCut online

Do this on your personal Mac, with your personal GitHub account. The first time takes about half an hour. Each new version after that takes about five minutes. Names of buttons on GitHub and Vercel can change a little.

## The first time

**1. Get the code**

1. Install GitHub Desktop from desktop.github.com and sign in as `capable-sharma`.
2. Choose File, then Clone Repository, then `BareCut`. Keep the folder somewhere easy, such as Documents.

**2. Put the website online**

1. Go to vercel.com and sign up with the same GitHub account. Choose the free Hobby plan.
2. Choose Add New, then Project, and import `BareCut`.
3. Project Name: `barecut`. This becomes the address, if it is free.
4. Root Directory: click Edit and choose `website`. This is important, because it keeps the app's code off the website.
5. Framework: Other. Leave everything else as it is, and click Deploy.
6. Open the address Vercel gives you. The page should work. Download does nothing yet, because the app file is not there.

Choose the address now and keep it. Every copy of BareCut will look there for updates. If you want your own address, such as `barecut.app`, add it in Vercel before the next step and use that one.

**3. Count visits and downloads**

In Vercel, open the project, then Analytics, and click Enable. Visits to `/downloaded` are your download count. It is an empty page that loads in the background when somebody clicks Download. The free plan shows about the last month, so write the number down once a month.

**4. Make the app files**

1. Double-click `Make website files.command`. If Apple's free tools are missing, it opens their installer. Run it again after that.
2. Type the website address when it asks.
3. Your Mac may ask to use a key in the Keychain. Type your Mac password and click Always Allow.
4. Your Mac may ask whether Terminal may control Finder. Click OK. Finder lays out the download window with its arrow.
5. Wait for DONE.

**5. Save the secret key**

Double-click `Back up update key.command`. Put the text from that file into your password manager, then delete the file. Without this key, you can never send an update again. Never put it on GitHub or in a chat.

**6. Publish**

1. In GitHub Desktop you see the changed files. Write a short note such as `BareCut 0.9.2 online`, click Commit, then Push.
2. Wait a minute, open your website, and click Download. Install it like a visitor would.
3. Click the red dot, then More. It should show the version and Check for updates.

**7. Make the code private**

On GitHub, open BareCut, then Settings, then General. At the bottom, choose Change visibility, then Private. The website keeps working. After your next push, check that Vercel published it: on the free plan, Vercel only accepts pushes to a private repository from your own GitHub account.

People who already copied the public code still have it.

## Every new version

1. Change the app, then test it with `Build BareCut.command`.
2. In `Info.plist`, raise both numbers. For example 0.9.2 to 0.9.3, and 12 to 13.
3. Write what changed in `What is new.txt`. People see these lines if they check for updates themselves.
4. Double-click `Make website files.command`.
5. In GitHub Desktop: Pull, Commit, Push.

The website updates by itself. BareCut puts the new version in by itself within about a day.

## If something goes wrong

| What you see | What to do |
| --- | --- |
| "This Mac does not have the secret key" | Use the Mac where you first made the files. To move the key, save the text from your password manager as `key.txt` on the Desktop, then run this in Terminal: `~/Library/Caches/BareCutBuild/Sparkle-2.9.4/bin/generate_keys --account barecut -f ~/Desktop/key.txt`. Delete the file afterwards |
| "The website already has build 12" | Raise both numbers in `Info.plist` |
| A bad version is online | Fix it and publish a higher number. People cannot go back to a lower one |
| The website did not change | In Vercel, open Deployments and read the error |

## Later, with an Apple account

Joining Apple's developer program removes the warning on the first open. People who already have BareCut move over through a normal update. Their Mac will probably ask for the three permissions once more. Keep the same update key and the same website address.
