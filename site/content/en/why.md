---
title: Why Hiwiski
description: 'Why Hiwiski exists: a family organiser that runs at home, without a cloud and without tracking, inspired by Immich.'
lead: What Hiwiski is built for — and what it deliberately is not.
---

## How it came about

With the birth of my son it became necessary to organise our everyday life better. Inspired by Immich, I wanted to build something similar myself. As I do not have much free time, I wanted to find out how far I would get with AI, and to use the project to learn every part of such a piece of software: from hosting a website and a VPS to publishing in the app stores. As a by-product we now have an app at home that helps us forget fewer things in a chaotic everyday life, plan the shopping ahead, and keep important information locally instead of in some cloud. My NAS is not reachable from the internet, so I concentrate on working offline.

— Daniel

## Principles

**Usable offline.** The apps should keep working without the server. In the evening everyone is at home, and then all devices sync.

**Platform-independent.** Every platform should be covered, so everyone can use Hiwiski. The web version and the app are nearly identical. Different versions should keep working together too.

**Simplicity.** A simple Docker setup; everything else is set up in the app. If you like, you can also use the app without a server.

## Your data stays with you

No cloud, no account with a provider, no telemetry. The logs stay on your server and leave it only when you send them yourself. How backups and moving to another machine work is under [Setup]({{< relref "setup" >}}).

## What Hiwiski is not

- **No file storage.** Images on recipes and pages, yes — a folder tree for any file, no. There are better projects for that.
- **No push notifications.** No additional services: the app creates notifications itself.
- **One instance per family.** The server is not multi-tenant. It is a hobby project for families.
- **No ads and no Pro tier.**

## Frequently asked questions {#faq}

The questions the self-hosting community asks most often — and my answers.

### Did you write Hiwiski with AI?

Yes, most of it is "vibe-coded" — on the premise of trying out agentic engineering in every area. I reviewed parts of the app myself; the server was written almost entirely by Claude. With my limited time the project would not be feasible without AI. Even so, I am committed to maintaining Hiwiski and to realising my ideas in it.

### Why not just use Nextcloud, Home Assistant or Mealie?

Many of the tools I looked at focus on a single area. From my everyday life as a developer I find YouTrack interesting, and some of its ideas have found their way into the project. At the moment Hiwiski is finding its shape: I am laying the building blocks, which can then be used easily for further ideas. The first of these ideas is the [digital pinboard]({{< relref "features/pinboard" >}}), where every family member can let off steam.

### Does my server have to be reachable from the internet?

No. The focus is very much on the apps' offline mode. People who are not into technology, in particular, do not necessarily want to make their NAS reachable from the internet. But the app should not be usable only at home — which is why it mirrors most of the data on the device and syncs as soon as it reaches the server again. If the server is to be reachable from the internet after all, switch on the [setup code]({{< relref "setup/installation#setup-code" >}}) before the first start.

### Does it run on my NAS or a Raspberry Pi?

Wherever Docker runs, on amd64 or arm64 — so on most NAS and mini PCs. I have not tested Hiwiski on a Raspberry Pi yet, but I plan a minimal setup for demonstration in the future.

### Is there single sign-on with OIDC or LDAP?

No. New members join by invitation and sign in with their own password. If single sign-on is wanted, it goes on the [roadmap]({{< relref "whats-new/roadmap" >}}).

### Does Hiwiski phone home?

There is no "home". The server Hiwiski runs on is the only address the app cares about — it does not even load images from other servers in a text by itself; they show as a link. And the server calls out nowhere. Only for an import and for subscribed calendars does it of course have to reach the address in question.

### What if an update goes wrong?

Before every update the server makes a backup by itself, and the images have fixed versions: going back is the old version in `.env` ([Updates]({{< relref "setup/updates" >}})). A backup can be restored at any time — on the same or a newer version, on a freshly set-up server too. And it is machine-readable: inside are the tables as JSON lines and all images, encrypted as a standard [age](https://age-encryption.org) file.

### What happens to my data if you stop?

I collect no data — it lies on your server. Should I stop, I will publish the project under the MIT license, and perhaps a new maintainer will turn up. But I do not plan to stop: our own use at home only began recently, and it will be around for a long time.

### What does it cost, and how can I support the project?

The server is free for non-commercial use, and it brings the web app along. The apps cost money in the app stores — if you want to support the project, buy them there. Bought once, they are for the whole family: through Family Sharing on Apple and the Family Library on Google, each on the platform it was bought on. Only the purchase is shared — everyone installs the app on their own device and signs in with their own account. That may cover the running costs, and that is enough for me; I do not want donations or sponsors. The apps are free as a [test version]({{< relref "apps" >}}) through TestFlight and Google Play, or you build them yourself. Hiwiski is a project for learning and for realising my ideas.

### Is it open source?

No, not in the OSI sense: Hiwiski is "source-available". If you are interested, you can read the code on [GitHub]({{< param "github" >}}) or have your agent review it.

### Why don't you take pull requests?

Mainly for lack of time, and because the project is still finding its shape. Later, pull requests under a contributor license agreement (CLA) would be possible — I have nothing against that.

## License and project

Hiwiski is under the [PolyForm Noncommercial License]({{< relref "license" >}}): free for private and non-commercial use. I do not take pull requests at the moment. Everything about development — bugs, wishes, questions — goes through [GitHub]({{< param "github" >}}).
