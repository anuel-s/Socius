# Socius

## Overview

**Socius** is a **decentralized social media platform** that enables users to interact, share, and monetize content without centralized control or censorship. It introduces **on-chain user profiles**, **content publishing**, **follower relationships**, **post interactions**, and **tipping mechanisms** powered by STX. Socius is designed to ensure transparency, data sovereignty, and creator empowerment.

## Key Features

* **Decentralized Identity**: Users register unique on-chain profiles with custom metadata and verification levels.
* **Censorship Resistance**: All posts, follows, and interactions are stored on-chain with moderation transparency.
* **Social Graph**: Enables following, unfollowing, and maintaining accurate follower and following counts.
* **Content Publishing**: Users can create, reply to, and manage posts with visibility settings and monetization options.
* **Post Interactions**: Includes likes, bookmarks, and replies tracked in an immutable registry.
* **Tip Economy**: Users can send and receive tips in STX, enabling content monetization and community support.
* **Notifications System**: On-chain alerts for likes, follows, replies, mentions, and tips.
* **Configurable Governance**: Admins can adjust platform fees and minimum tipping thresholds.

## Contract Components

### Data Maps

* **`profile-registry`**: Stores user profiles and metadata.
* **`follow-registry`**: Tracks user following relationships.
* **`post-registry`**: Maintains posts, replies, and related engagement data.
* **`interaction-registry`**: Logs user interactions such as likes and bookmarks.
* **`notification-registry`**: Stores notifications for all user events.

### Data Variables

* **`post-counter`**: Tracks total posts created.
* **`notification-counter`**: Sequential ID tracker for notifications.
* **`fee-rate`**: Platform fee percentage applied to tips.
* **`fee-collector`**: Address receiving collected platform fees.
* **`max-content-length`** and **`min-tip-threshold`**: Platform-wide limits for post content and tip amount.

### Core Functionalities

#### User Management

* **`new-user`**: Registers a new profile with bio, username, and optional avatar.
* **`edit-profile`**: Allows users to update their profile metadata.

#### Social Graph

* **`add-follow`** / **`remove-follow`**: Enables following or unfollowing between users with automatic counter updates.

#### Content Interaction

* **`new-post`**: Creates public or restricted posts, optionally as replies.
* **`add-like`** / **`remove-like`**: Allows users to like or unlike posts, updating counts accordingly.

#### Monetization

* **`transfer-tip`**: Sends STX tips between users with automatic fee deductions and notification triggers.

#### Notifications

* **`emit-notification`**: Creates notifications for actions such as follows, likes, replies, and tips.
* **`read-notification`**: Marks a user’s notification as read.

#### Administration

* **`set-fee-rate`**: Adjusts platform fee percentage (up to 10%).
* **`set-min-tip`**: Updates the minimum allowable tip amount.

### Read-Only Functions

* **`fetch-profile`**, **`fetch-post`**, **`fetch-notification`**: Retrieve user, post, and notification details.
* **`check-following`**, **`fetch-interaction`**: Query relationships and interaction states.
* **`fetch-post-counter`**, **`fetch-notification-counter`**: Return system counters.
* **`fetch-fee-rate`**, **`fetch-min-tip`**, **`fetch-balance`**: Display platform configurations and balances.

## Summary

**Socius** redefines social networking through decentralization, empowering users with **ownership, privacy, and earning capability**. With verifiable on-chain identities, peer-to-peer engagement, and integrated STX tipping, Socius eliminates centralized moderation and revenue gatekeeping, creating a self-sustaining, censorship-resistant social ecosystem.
