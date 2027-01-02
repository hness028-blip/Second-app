/// Owner 1 Jan: a post brings its own moving frame. It goes on by itself when the post arrives, can be
/// taken off and put on again, and goes away together with the post.
library;

import 'ownerplus.dart' show kRolePower;
import 'state.dart';

/// post -> its frame (assets/<frame>.zip + .png, with a hole in kFrameHole). A post that is not here has no frame.
Map<String, String> kPostFrame = {
  'OWNER': 'frame_pulse_post_owner',
  'Co-Owner': 'frame_pulse_post_coowner',
  'CEO': 'frame_pulse_post_ceo',
  'Super Admin': 'frame_pulse_post_sadmin',
  'Admin': 'frame_pulse_post_admin',
  'Official': 'frame_pulse_post_official',
  'Super Manager': 'frame_pulse_post_supermanager',
  'Manager': 'frame_pulse_post_manager',
  'Supervisor': 'frame_pulse_post_supervisor',
  'Moderator': 'frame_pulse_post_moderator',
  'Super BD': 'frame_pulse_post_superbd',
  'BD': 'frame_pulse_post_bd',
  'Super Agency': 'frame_pulse_post_superagency',
  'Agency': 'frame_pulse_post_agency',
  'Agent': 'frame_pulse_post_agent',
  'Super Reseller': 'frame_pulse_post_superreseller',
  'VIP Reseller': 'frame_pulse_post_vipreseller',
  'Reseller': 'frame_pulse_post_reseller',
  'Sub Reseller': 'frame_pulse_post_subreseller',
  'Super Host': 'frame_pulse_post_superhost',
  'Host': 'frame_pulse_post_host',
  'CS': 'frame_pulse_post_cs',
};

/// 'frame_pulse_post_*' never comes from the Store, VIP or a box: only from a post
bool isPostFrame(String fr) => fr.startsWith('frame_pulse_post_');

/// the frames of these posts, highest post first
List<(String, String)> postFramesOf(Iterable<String> roles) {
  final l = [for (final r in roles.toSet()) if (kPostFrame[r] != null) r];
  l.sort((a, b) => (kRolePower[b] ?? 0).compareTo(kRolePower[a] ?? 0));
  return [for (final r in l) (r, kPostFrame[r]!)];
}

/// Brings my frame in line with my posts; true when something changed (the caller saves and publishes).
/// Only a NEW post puts its frame on, so a frame that was taken off stays off.
bool postFrameCheck(List<String> roles) {
  final mine = [for (final e in postFramesOf(roles)) e.$2], now = mine.join('|');
  final had = Me.postFr.split('|').toSet();
  final gone = isPostFrame(Me.frame) && !mine.contains(Me.frame); // its post was taken away
  if (!gone && now == Me.postFr) return false;
  Me.postFr = now;
  if (gone) Me.frame = mine.isEmpty ? '' : mine.first;
  // the owner picks for himself: only when he wears nothing yet
  if (mine.isNotEmpty && !had.contains(mine.first) && (!Me.isOwner || Me.frame.isEmpty)) Me.frame = mine.first;
  return true;
}

/// "Wear again" after the frame was taken off: the frame of my post, else the one of my level
String frameAgain(List<String> roles) {
  final mine = postFramesOf(roles);
  return mine.isEmpty ? '' : mine.first.$2;
}
