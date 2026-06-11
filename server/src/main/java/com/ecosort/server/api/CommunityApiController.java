package com.ecosort.server.api;

import com.ecosort.server.common.ApiException;
import com.ecosort.server.domain.*;
import com.ecosort.server.repository.*;
import com.ecosort.server.service.SessionUserService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Locale;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class CommunityApiController {
    private final SessionUserService sessionUser;
    private final CommunityRepo communities;
    private final CommunityMemberRepo members;
    private final PostRepo posts;
    private final PostReactionRepo reactions;
    private final PostCommentRepo comments;
    private final EventRepo events;
    private final EventParticipantRepo participants;
    private final PointTransactionRepo pointTransactions;
    private final ReportRepo reports;

    public CommunityApiController(SessionUserService sessionUser, CommunityRepo communities, CommunityMemberRepo members, PostRepo posts, PostReactionRepo reactions, PostCommentRepo comments, EventRepo events, EventParticipantRepo participants, PointTransactionRepo pointTransactions, ReportRepo reports) {
        this.sessionUser = sessionUser;
        this.communities = communities;
        this.members = members;
        this.posts = posts;
        this.reactions = reactions;
        this.comments = comments;
        this.events = events;
        this.participants = participants;
        this.pointTransactions = pointTransactions;
        this.reports = reports;
    }

    @GetMapping("/me")
    @Transactional(readOnly = true)
    public UserDto me(HttpServletRequest request) {
        return UserDto.from(sessionUser.requireUser(request));
    }

    @GetMapping("/communities")
    @Transactional(readOnly = true)
    public List<CommunityDto> listCommunities(HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        return communities.findAll().stream()
                .map(c -> CommunityDto.from(c, members.findByCommunityAndUser(c, user).orElse(null), members.countByCommunityAndStatus(c, "ACTIVE")))
                .toList();
    }

    @PostMapping("/communities")
    @Transactional
    public CommunityDto createCommunity(@Valid @RequestBody CommunityRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = new Community();
        applyCommunity(community, body);
        community.setCreatedBy(user);
        community = communities.save(community);
        CommunityMember owner = new CommunityMember();
        owner.setCommunity(community);
        owner.setUser(user);
        owner.setRole("OWNER");
        owner.setStatus("ACTIVE");
        members.save(owner);
        return CommunityDto.from(community, owner, 1);
    }

    @PutMapping("/communities/{communityId}")
    @Transactional
    public CommunityDto updateCommunity(@PathVariable Long communityId, @Valid @RequestBody CommunityRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        requireManager(community, user);
        applyCommunity(community, body);
        community.touch();
        return CommunityDto.from(communities.save(community), members.findByCommunityAndUser(community, user).orElse(null), members.countByCommunityAndStatus(community, "ACTIVE"));
    }

    @DeleteMapping("/communities/{communityId}")
    @Transactional
    public Map<String, Object> deleteCommunity(@PathVariable Long communityId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        CommunityMember member = requireActiveMember(community, user);
        if (!"OWNER".equals(member.getRole())) throw new ApiException(HttpStatus.FORBIDDEN, "Owner permission required.");
        if (members.countByCommunityAndStatus(community, "ACTIVE") > 1 || !posts.findByCommunityOrderByCreatedAtDesc(community).isEmpty() || !events.findByCommunityOrderByStartTimeAsc(community).isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Only an empty community can be deleted.");
        }
        members.delete(member);
        communities.delete(community);
        return Map.of("success", true);
    }

    @PostMapping("/communities/{communityId}/join")
    @Transactional
    public CommunityDto joinCommunity(@PathVariable Long communityId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        CommunityMember member = members.findByCommunityAndUser(community, user).orElseGet(() -> {
            CommunityMember created = new CommunityMember();
            created.setCommunity(community);
            created.setUser(user);
            created.setRole("MEMBER");
            return created;
        });
        member.setStatus("PUBLIC".equals(community.getVisibility()) ? "ACTIVE" : "PENDING");
        CommunityMember saved = members.save(member);
        return CommunityDto.from(community, saved, members.countByCommunityAndStatus(community, "ACTIVE"));
    }

    @GetMapping("/communities/{communityId}/members")
    @Transactional(readOnly = true)
    public List<MemberDto> listMembers(@PathVariable Long communityId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        requireActiveMember(community, user);
        return members.findByCommunityAndStatusOrderByJoinedAtAsc(community, "ACTIVE").stream().map(MemberDto::from).toList();
    }

    @GetMapping("/communities/{communityId}/admins")
    @Transactional(readOnly = true)
    public List<MemberDto> listAdmins(@PathVariable Long communityId) {
        Community community = findCommunity(communityId);
        return members.findByCommunityAndStatusOrderByJoinedAtAsc(community, "ACTIVE").stream()
                .filter(member -> isModeratorRole(member.getRole()))
                .map(MemberDto::from)
                .toList();
    }

    @PutMapping("/communities/{communityId}/members/{memberId}/role")
    @Transactional
    public MemberDto updateMemberRole(@PathVariable Long communityId, @PathVariable Long memberId, @RequestBody RoleRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        requireManager(community, user);
        CommunityMember member = findMember(community, memberId);
        if ("OWNER".equals(member.getRole())) throw new ApiException(HttpStatus.BAD_REQUEST, "Owner role cannot be changed.");
        member.setRole(normalizeRole(body.role()));
        return MemberDto.from(members.save(member));
    }

    @DeleteMapping("/communities/{communityId}/members/{memberId}")
    @Transactional
    public Map<String, Object> removeMember(@PathVariable Long communityId, @PathVariable Long memberId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        requireManager(community, user);
        CommunityMember member = findMember(community, memberId);
        if ("OWNER".equals(member.getRole())) throw new ApiException(HttpStatus.BAD_REQUEST, "Owner cannot be removed.");
        member.setStatus("LEFT");
        members.save(member);
        return Map.of("success", true);
    }

    @GetMapping("/communities/{communityId}/join-requests")
    @Transactional(readOnly = true)
    public List<JoinRequestDto> listJoinRequests(@PathVariable Long communityId, HttpServletRequest request) {
        Community community = findCommunity(communityId);
        requireManager(community, sessionUser.requireUser(request));
        return members.findByCommunityAndStatusOrderByJoinedAtAsc(community, "PENDING").stream().map(JoinRequestDto::from).toList();
    }

    @PostMapping("/communities/{communityId}/join-requests/{memberId}/approve")
    @Transactional
    public Map<String, Object> approveJoinRequest(@PathVariable Long communityId, @PathVariable Long memberId, HttpServletRequest request) {
        Community community = findCommunity(communityId);
        requireManager(community, sessionUser.requireUser(request));
        CommunityMember member = findMember(community, memberId);
        member.setStatus("ACTIVE");
        members.save(member);
        return Map.of("success", true);
    }

    @PostMapping("/communities/{communityId}/join-requests/{memberId}/reject")
    @Transactional
    public Map<String, Object> rejectJoinRequest(@PathVariable Long communityId, @PathVariable Long memberId, HttpServletRequest request) {
        Community community = findCommunity(communityId);
        requireManager(community, sessionUser.requireUser(request));
        CommunityMember member = findMember(community, memberId);
        member.setStatus("LEFT");
        members.save(member);
        return Map.of("success", true);
    }

    @PostMapping("/communities/{communityId}/leave")
    @Transactional
    public Map<String, Object> leaveCommunity(@PathVariable Long communityId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        CommunityMember member = members.findByCommunityAndUser(community, user).orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "You are not a member of this community."));
        if ("OWNER".equals(member.getRole())) throw new ApiException(HttpStatus.BAD_REQUEST, "Owner cannot leave the managed community.");
        member.setStatus("LEFT");
        members.save(member);
        return Map.of("success", true);
    }

    @GetMapping("/communities/{communityId}/posts")
    @Transactional(readOnly = true)
    public List<PostDto> listPosts(@PathVariable Long communityId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        requireCanView(community, user);
        return posts.findByCommunityAndStatusOrderByCreatedAtDesc(community, "APPROVED").stream().map(post -> postDto(post, user)).toList();
    }

    @GetMapping("/communities/{communityId}/posts/pending")
    @Transactional(readOnly = true)
    public List<PostDto> listPendingPosts(@PathVariable Long communityId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        requireModerator(community, user);
        return posts.findByCommunityAndStatusOrderByCreatedAtDesc(community, "PENDING").stream().map(post -> postDto(post, user)).toList();
    }

    @PostMapping("/communities/{communityId}/posts")
    @Transactional
    public PostDto createPost(@PathVariable Long communityId, @Valid @RequestBody CreatePostRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        CommunityMember member = requireActiveMember(community, user);
        String content = clean(body.content());
        if (content.isBlank()) throw new ApiException(HttpStatus.BAD_REQUEST, "Nội dung bài viết không được để trống.");

        boolean moderator = isModeratorRole(member.getRole());
        String type = normalizePostType(body.type(), content, moderator);
        String title = clean(body.title());
        if (title.isBlank()) title = generateTitle(content, type);

        Post post = new Post();
        post.setCommunity(community);
        post.setAuthor(user);
        post.setType(type);
        post.setTitle(title);
        post.setContent(content);
        post.setTags(normalizeTags(body.tags(), content));

        boolean canPostDirectly = moderator;
        post.setStatus(canPostDirectly ? "APPROVED" : "PENDING");
        if (canPostDirectly) {
            post.setApprovedBy(user);
            post.setApprovedAt(LocalDateTime.now());
        }
        return postDto(posts.save(post), user);
    }

    @PostMapping("/posts/{postId}/approve")
    @Transactional
    public PostDto approvePost(@PathVariable Long postId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Post post = findPost(postId);
        requireModerator(post.getCommunity(), user);
        if ("APPROVED".equals(post.getStatus())) return postDto(post, user);
        if (!"PENDING".equals(post.getStatus())) throw new ApiException(HttpStatus.BAD_REQUEST, "Only pending posts can be approved.");
        post.setStatus("APPROVED");
        post.setApprovedBy(user);
        post.setApprovedAt(LocalDateTime.now());
        post.touch();
        addPoints(post.getAuthor(), "POST_APPROVED", post.getId(), 5, "Bài viết được duyệt: " + post.getTitle());
        return postDto(posts.save(post), user);
    }

    @PutMapping("/posts/{postId}")
    @Transactional
    public PostDto updatePost(@PathVariable Long postId, @Valid @RequestBody CreatePostRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Post post = findPost(postId);
        CommunityMember member = requireActiveMember(post.getCommunity(), user);
        if (!post.getAuthor().getId().equals(user.getId()) && !isModeratorRole(member.getRole())) throw new ApiException(HttpStatus.FORBIDDEN, "Post owner or moderator permission required.");
        String content = clean(body.content());
        if (content.isBlank()) throw new ApiException(HttpStatus.BAD_REQUEST, "Post content is required.");
        post.setContent(content);
        post.setType(normalizePostType(body.type(), content, isModeratorRole(member.getRole())));
        String title = clean(body.title());
        post.setTitle(title.isBlank() ? generateTitle(content, post.getType()) : title);
        post.setTags(normalizeTags(body.tags(), content));
        post.touch();
        return postDto(posts.save(post), user);
    }

    @DeleteMapping("/posts/{postId}")
    @Transactional
    public Map<String, Object> deletePost(@PathVariable Long postId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Post post = findPost(postId);
        CommunityMember member = requireActiveMember(post.getCommunity(), user);
        if (!post.getAuthor().getId().equals(user.getId()) && !isModeratorRole(member.getRole())) throw new ApiException(HttpStatus.FORBIDDEN, "Post owner or moderator permission required.");
        post.setStatus("DELETED");
        post.touch();
        posts.save(post);
        return Map.of("success", true);
    }

    @PostMapping("/posts/{postId}/reject")
    @Transactional
    public PostDto rejectPost(@PathVariable Long postId, @RequestBody(required = false) RejectRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Post post = findPost(postId);
        requireModerator(post.getCommunity(), user);
        post.setStatus("REJECTED");
        post.setRejectionReason(body == null ? null : body.reason());
        post.touch();
        return postDto(posts.save(post), user);
    }

    @GetMapping("/posts/{postId}/comments")
    @Transactional(readOnly = true)
    public List<CommentDto> listComments(@PathVariable Long postId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Post post = findPost(postId);
        requireActiveMember(post.getCommunity(), user);
        return comments.findByPostAndStatusOrderByCreatedAtDesc(post, "VISIBLE").stream().map(CommentDto::from).toList();
    }

    @PostMapping("/posts/{postId}/comments")
    @Transactional
    public CommentDto addComment(@PathVariable Long postId, @Valid @RequestBody CreateCommentRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Post post = findPost(postId);
        requireActiveMember(post.getCommunity(), user);
        PostComment comment = new PostComment();
        comment.setPost(post);
        comment.setAuthor(user);
        comment.setContent(body.content());
        comment.setStatus("VISIBLE");
        return CommentDto.from(comments.save(comment));
    }

    @PostMapping("/posts/{postId}/reports")
    @Transactional
    public ReportDto reportPost(@PathVariable Long postId, @Valid @RequestBody ReportRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Post post = findPost(postId);
        requireActiveMember(post.getCommunity(), user);
        return ReportDto.from(createReport(user, "POST", postId, body));
    }

    @PostMapping("/comments/{commentId}/reports")
    @Transactional
    public ReportDto reportComment(@PathVariable Long commentId, @Valid @RequestBody ReportRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        PostComment comment = comments.findById(commentId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Comment not found."));
        requireActiveMember(comment.getPost().getCommunity(), user);
        return ReportDto.from(createReport(user, "COMMENT", commentId, body));
    }

    @DeleteMapping("/comments/{commentId}")
    @Transactional
    public Map<String, Object> hideComment(@PathVariable Long commentId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        PostComment comment = comments.findById(commentId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Comment not found."));
        boolean ownComment = comment.getAuthor().getId().equals(user.getId());
        if (!ownComment) requireModerator(comment.getPost().getCommunity(), user);
        comment.setStatus("DELETED");
        comment.touch();
        comments.save(comment);
        return Map.of("success", true);
    }

    @GetMapping("/communities/{communityId}/events")
    @Transactional(readOnly = true)
    public List<EventDto> listEvents(@PathVariable Long communityId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        requireCanView(community, user);
        return events.findByCommunityOrderByStartTimeAsc(community).stream().map(e -> EventDto.from(e, participants.findByEventAndUser(e, user).orElse(null))).toList();
    }

    @PostMapping("/communities/{communityId}/events")
    @Transactional
    public EventDto createEvent(@PathVariable Long communityId, @Valid @RequestBody EventRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        requireModerator(community, user);
        CommunityEvent event = new CommunityEvent();
        event.setCommunity(community);
        event.setCreatedBy(user);
        applyEvent(event, body);
        return EventDto.from(events.save(event), null);
    }

    @PutMapping("/events/{eventId}")
    @Transactional
    public EventDto updateEvent(@PathVariable Long eventId, @Valid @RequestBody EventRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        CommunityEvent event = findEvent(eventId);
        requireModerator(event.getCommunity(), user);
        applyEvent(event, body);
        return EventDto.from(events.save(event), participants.findByEventAndUser(event, user).orElse(null));
    }

    @DeleteMapping("/events/{eventId}")
    @Transactional
    public Map<String, Object> deleteEvent(@PathVariable Long eventId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        CommunityEvent event = findEvent(eventId);
        requireModerator(event.getCommunity(), user);
        event.setStatus("CANCELLED");
        events.save(event);
        return Map.of("success", true);
    }

    @PostMapping("/events/{eventId}/register")
    @Transactional
    public EventDto registerEvent(@PathVariable Long eventId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        CommunityEvent event = findEvent(eventId);
        requireActiveMember(event.getCommunity(), user);
        if (!"OPEN".equals(event.getStatus())) throw new ApiException(HttpStatus.BAD_REQUEST, "Event registration is closed.");
        if (event.getMaxParticipants() != null && participants.countByEventAndStatusIn(event, List.of("REGISTERED", "ATTENDED")) >= event.getMaxParticipants()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Event is full.");
        }
        EventParticipant participant = participants.findByEventAndUser(event, user).orElseGet(() -> {
            EventParticipant created = new EventParticipant();
            created.setEvent(event);
            created.setUser(user);
            return created;
        });
        participant.setStatus("REGISTERED");
        participants.save(participant);
        return EventDto.from(event, participant);
    }

    @GetMapping("/events/{eventId}/participants")
    @Transactional(readOnly = true)
    public List<EventParticipantDto> listEventParticipants(@PathVariable Long eventId, HttpServletRequest request) {
        CommunityEvent event = findEvent(eventId);
        requireModerator(event.getCommunity(), sessionUser.requireUser(request));
        return participants.findByEventOrderByRegisteredAtAsc(event).stream().map(EventParticipantDto::from).toList();
    }

    @PostMapping("/events/{eventId}/confirm-attendance")
    @Transactional
    public EventDto confirmAttendance(@PathVariable Long eventId, @Valid @RequestBody ConfirmAttendanceRequest body, HttpServletRequest request) {
        User moderator = sessionUser.requireUser(request);
        CommunityEvent event = findEvent(eventId);
        requireModerator(event.getCommunity(), moderator);
        EventParticipant participant = participants.findById(body.participantId()).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Participant not found."));
        if (!participant.getEvent().getId().equals(eventId)) throw new ApiException(HttpStatus.BAD_REQUEST, "Participant does not belong to this event.");
        User target = participant.getUser();
        if ("ATTENDED".equals(participant.getStatus())) return EventDto.from(event, participant);
        participant.setStatus("ATTENDED");
        participant.setCheckedInAt(LocalDateTime.now());
        participant.setConfirmedBy(moderator);
        participants.save(participant);
        addPoints(target, "EVENT_ATTENDED", event.getId(), event.getRewardPoints(), "Tham gia sự kiện: " + event.getTitle());
        return EventDto.from(event, participant);
    }

    @GetMapping("/communities/{communityId}/ranking")
    @Transactional(readOnly = true)
    public List<RankingDto> ranking(@PathVariable Long communityId, HttpServletRequest request) {
        Community community = findCommunity(communityId);
        requireActiveMember(community, sessionUser.requireUser(request));
        List<CommunityMember> ranked = members.findByCommunityAndStatusOrderByJoinedAtAsc(community, "ACTIVE").stream()
                .sorted((a, b) -> Integer.compare(b.getUser().getTotalPoints(), a.getUser().getTotalPoints())).toList();
        java.util.ArrayList<RankingDto> result = new java.util.ArrayList<>();
        for (int i = 0; i < ranked.size(); i++) result.add(RankingDto.from(ranked.get(i).getUser(), i + 1));
        return result;
    }

    @GetMapping("/communities/{communityId}/reports")
    @Transactional(readOnly = true)
    public List<ReportDto> listReports(@PathVariable Long communityId, HttpServletRequest request) {
        Community community = findCommunity(communityId);
        requireModerator(community, sessionUser.requireUser(request));
        return reports.findAll().stream().filter(r -> reportBelongsTo(r, communityId)).map(ReportDto::from).toList();
    }

    @PostMapping("/reports/{reportId}/resolve")
    @Transactional
    public Map<String, Object> resolveReport(@PathVariable Long reportId, @RequestBody ResolveReportRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Report report = reports.findById(reportId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Report not found."));
        Long communityId = reportCommunityId(report);
        if (communityId == null) throw new ApiException(HttpStatus.BAD_REQUEST, "Unsupported report target.");
        requireModerator(findCommunity(communityId), user);
        report.setStatus("DISMISSED".equals(clean(body.action()).toUpperCase(Locale.ROOT)) ? "REJECTED" : "RESOLVED");
        report.setHandledBy(user);
        report.setHandledAt(LocalDateTime.now());
        reports.save(report);
        return Map.of("success", true);
    }

    private Community findCommunity(Long id) { return communities.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Community not found.")); }
    private Post findPost(Long id) { return posts.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Post not found.")); }
    private CommunityEvent findEvent(Long id) { return events.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Event not found.")); }
    private CommunityMember findMember(Community community, Long id) {
        CommunityMember member = members.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Member not found."));
        if (!member.getCommunity().getId().equals(community.getId())) throw new ApiException(HttpStatus.BAD_REQUEST, "Member does not belong to this community.");
        return member;
    }

    private CommunityMember requireActiveMember(Community community, User user) {
        CommunityMember member = members.findByCommunityAndUser(community, user).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "You must join this community first."));
        if (!"ACTIVE".equals(member.getStatus())) throw new ApiException(HttpStatus.FORBIDDEN, "Membership is not active.");
        return member;
    }

    private void requireModerator(Community community, User user) {
        CommunityMember member = requireActiveMember(community, user);
        if (!isModeratorRole(member.getRole())) throw new ApiException(HttpStatus.FORBIDDEN, "Moderator permission required.");
    }

    private void requireManager(Community community, User user) {
        CommunityMember member = requireActiveMember(community, user);
        if (!"OWNER".equals(member.getRole()) && !"ADMIN".equals(member.getRole())) throw new ApiException(HttpStatus.FORBIDDEN, "Manager permission required.");
    }

    private void requireCanView(Community community, User user) {
        if (!"PUBLIC".equals(community.getVisibility())) requireActiveMember(community, user);
    }

    private boolean isModeratorRole(String role) { return "OWNER".equals(role) || "ADMIN".equals(role) || "MODERATOR".equals(role); }

    private void addPoints(User user, String sourceType, Long sourceId, int points, String description) {
        if (points <= 0) return;
        if (pointTransactions.existsByUserAndSourceTypeAndSourceId(user, sourceType, sourceId)) return;
        user.setTotalPoints(user.getTotalPoints() + points);
        user.touch();
        PointTransaction tx = new PointTransaction();
        tx.setUser(user);
        tx.setSourceType(sourceType);
        tx.setSourceId(sourceId);
        tx.setPoints(points);
        tx.setDescription(description);
        pointTransactions.save(tx);
    }

    private String clean(String value) { return value == null ? "" : value.trim(); }

    private PostDto postDto(Post post, User user) {
        String myReaction = user == null ? null : reactions.findByPostAndUser(post, user).map(PostReaction::getType).orElse(null);
        return PostDto.from(post, reactions.countByPost(post), comments.countByPostAndStatus(post, "VISIBLE"), myReaction);
    }

    private void applyCommunity(Community community, CommunityRequest body) {
        String name = clean(body.name());
        if (name.isBlank()) throw new ApiException(HttpStatus.BAD_REQUEST, "Community name is required.");
        String visibility = clean(body.visibility()).toUpperCase(Locale.ROOT);
        if (!List.of("PUBLIC", "PRIVATE", "INVITE_ONLY").contains(visibility)) visibility = "PUBLIC";
        community.setName(name);
        community.setDescription(clean(body.description()));
        community.setCategory(clean(body.category()));
        community.setVisibility(visibility);
    }

    private void applyEvent(CommunityEvent event, EventRequest body) {
        String title = clean(body.title());
        if (title.isBlank()) throw new ApiException(HttpStatus.BAD_REQUEST, "Event title is required.");
        if (body.startTime() == null) throw new ApiException(HttpStatus.BAD_REQUEST, "Event start time is required.");
        event.setTitle(title);
        event.setDescription(clean(body.description()));
        event.setLocation(clean(body.location()));
        event.setStartTime(body.startTime());
        event.setMaxParticipants(body.maxParticipants() == null || body.maxParticipants() <= 0 ? null : body.maxParticipants());
        event.setRewardPoints(body.rewardPoints() == null ? 0 : Math.max(0, body.rewardPoints()));
        String status = clean(body.status()).toUpperCase(Locale.ROOT);
        if (!status.isBlank()) {
            if (!List.of("DRAFT", "OPEN", "CLOSED", "CANCELLED", "FINISHED").contains(status)) throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid event status.");
            event.setStatus(status);
        }
    }

    private String normalizeRole(String value) {
        String role = clean(value).toUpperCase(Locale.ROOT);
        if (!List.of("MEMBER", "MODERATOR", "ADMIN").contains(role)) throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid member role.");
        return role;
    }

    private Report createReport(User user, String targetType, Long targetId, ReportRequest body) {
        Report report = new Report();
        report.setReporter(user);
        report.setTargetType(targetType);
        report.setTargetId(targetId);
        report.setReason(clean(body.reason()));
        report.setDetail(clean(body.details()));
        return reports.save(report);
    }

    private boolean reportBelongsTo(Report report, Long communityId) {
        return communityId.equals(reportCommunityId(report));
    }

    private Long reportCommunityId(Report report) {
        if ("POST".equals(report.getTargetType())) return posts.findById(report.getTargetId()).map(p -> p.getCommunity().getId()).orElse(null);
        if ("COMMENT".equals(report.getTargetType())) return comments.findById(report.getTargetId()).map(c -> c.getPost().getCommunity().getId()).orElse(null);
        return null;
    }

    private String normalizePostType(String requested, String content, boolean moderator) {
        String type = clean(requested).toUpperCase(Locale.ROOT);
        if (type.isBlank()) type = inferPostType(content);
        if ("SHARE".equals(type)) type = "EXPERIENCE";
        if (!List.of("QUESTION", "EXPERIENCE", "HELP_REQUEST", "CALL_TO_ACTION", "EVENT_RECAP", "FEEDBACK", "ANNOUNCEMENT").contains(type)) type = inferPostType(content);
        if ("ANNOUNCEMENT".equals(type) && !moderator) type = "EXPERIENCE";
        return type;
    }

    private String inferPostType(String content) {
        String c = content.toLowerCase(Locale.ROOT);
        if (c.contains("?") || c.contains("cho mình hỏi") || c.contains("làm sao") || c.contains("có nên") || c.contains("ai biết")) return "QUESTION";
        if (c.contains("cần người") || c.contains("tham gia") || c.contains("đăng ký") || c.contains("tình nguyện") || c.contains("cuối tuần")) return "CALL_TO_ACTION";
        if (c.contains("đã hoàn thành") || c.contains("kết quả") || c.contains("thu gom được") || c.contains("tổng kết")) return "EVENT_RECAP";
        if (c.contains("góp ý") || c.contains("đề xuất") || c.contains("nên thêm") || c.contains("cải thiện")) return "FEEDBACK";
        if (c.contains("giúp") || c.contains("hỗ trợ") || c.contains("cần hỗ trợ")) return "HELP_REQUEST";
        return "EXPERIENCE";
    }

    private String generateTitle(String content, String type) {
        String prefix = switch (type) {
            case "QUESTION" -> "Câu hỏi";
            case "HELP_REQUEST" -> "Nhờ hỗ trợ";
            case "CALL_TO_ACTION" -> "Kêu gọi tham gia";
            case "EVENT_RECAP" -> "Báo cáo kết quả";
            case "FEEDBACK" -> "Góp ý";
            case "ANNOUNCEMENT" -> "Thông báo";
            default -> "Chia sẻ";
        };
        String text = content.replaceAll("\\s+", " ").trim();
        if (text.length() > 56) text = text.substring(0, 56) + "...";
        return prefix + ": " + text;
    }

    private String normalizeTags(List<String> requestedTags, String content) {
        List<String> tags = requestedTags == null ? List.of() : requestedTags.stream().map(this::clean).filter(s -> !s.isBlank()).distinct().limit(8).toList();
        if (!tags.isEmpty()) return String.join(",", tags);
        String c = content.toLowerCase(Locale.ROOT);
        java.util.ArrayList<String> inferred = new java.util.ArrayList<>();
        if (c.contains("nhựa") || c.contains("chai")) inferred.add("plastic");
        if (c.contains("giấy") || c.contains("carton")) inferred.add("paper_carton");
        if (c.contains("pin") || c.contains("nguy hại") || c.contains("hóa chất")) inferred.add("hazardous");
        if (c.contains("hữu cơ") || c.contains("compost") || c.contains("thức ăn")) inferred.add("organic");
        if (c.contains("sự kiện") || c.contains("tình nguyện")) inferred.add("event");
        if (c.contains("điểm thu") || c.contains("thu gom")) inferred.add("collection_point");
        return String.join(",", inferred.stream().distinct().limit(8).toList());
    }

    public record CreatePostRequest(String type, String title, @NotBlank String content, List<String> tags) {}
    public record CreateCommentRequest(@NotBlank String content) {}
    public record RejectRequest(String reason) {}
    public record ConfirmAttendanceRequest(@NotNull Long participantId) {}
    public record CommunityRequest(@NotBlank String name, String description, String category, String visibility) {}
    public record RoleRequest(@NotBlank String role) {}
    public record EventRequest(@NotBlank String title, String description, String location, @NotNull LocalDateTime startTime, Integer maxParticipants, Integer rewardPoints, String status) {}
    public record ReportRequest(@NotBlank String reason, String details) {}
    public record ResolveReportRequest(String action, String note) {}

    public record UserDto(Long id, String displayName, String email, Integer totalPoints) { static UserDto from(User u) { return new UserDto(u.getId(), u.getDisplayName(), u.getEmail(), u.getTotalPoints()); } }
    public record CommunityDto(Long id, String name, String description, String category, String visibility, boolean joined, String role, long memberCount) { static CommunityDto from(Community c, CommunityMember m, long memberCount) { return new CommunityDto(c.getId(), c.getName(), c.getDescription(), c.getCategory(), c.getVisibility(), m != null && "ACTIVE".equals(m.getStatus()), m == null ? null : m.getRole(), memberCount); } }
    public record PostDto(Long id, Long communityId, Long authorId, String authorName, String type, String title, String content, String status, String createdAt, List<String> tags, long reactionCount, long commentCount, String myReaction) { static PostDto from(Post p, long reactionCount, long commentCount, String myReaction) { return new PostDto(p.getId(), p.getCommunity().getId(), p.getAuthor().getId(), p.getAuthor().getDisplayName(), p.getType(), p.getTitle(), p.getContent(), p.getStatus(), p.getCreatedAt().toString(), splitTags(p.getTags()), reactionCount, commentCount, myReaction); } }
    public record CommentDto(Long id, Long postId, Long authorId, String authorName, String content, String createdAt) { static CommentDto from(PostComment c) { return new CommentDto(c.getId(), c.getPost().getId(), c.getAuthor().getId(), c.getAuthor().getDisplayName(), c.getContent(), c.getCreatedAt().toString()); } }
    public record EventDto(Long id, Long communityId, String title, String description, String location, String startTime, Integer maxParticipants, Integer rewardPoints, String status, String participantStatus, Long participantId) { static EventDto from(CommunityEvent e, EventParticipant p) { return new EventDto(e.getId(), e.getCommunity().getId(), e.getTitle(), e.getDescription(), e.getLocation(), e.getStartTime().toString(), e.getMaxParticipants(), e.getRewardPoints(), e.getStatus(), p == null ? null : p.getStatus(), p == null ? null : p.getId()); } }
    public record MemberDto(Long id, Long userId, String displayName, String email, String photoUrl, String role, Integer contributionPoints, String joinedAt) { static MemberDto from(CommunityMember m) { User u = m.getUser(); return new MemberDto(m.getId(), u.getId(), u.getDisplayName(), u.getEmail(), u.getPhotoUrl(), m.getRole(), u.getTotalPoints(), m.getJoinedAt().toString()); } }
    public record JoinRequestDto(Long id, Long userId, String displayName, String email, String message, String status, String createdAt) { static JoinRequestDto from(CommunityMember m) { User u = m.getUser(); return new JoinRequestDto(m.getId(), u.getId(), u.getDisplayName(), u.getEmail(), null, m.getStatus(), m.getJoinedAt().toString()); } }
    public record RankingDto(Long userId, String displayName, String photoUrl, Integer points, int rank) { static RankingDto from(User u, int rank) { return new RankingDto(u.getId(), u.getDisplayName(), u.getPhotoUrl(), u.getTotalPoints(), rank); } }
    public record ReportDto(Long id, String targetType, Long targetId, String reason, String details, String status, String reporterName, String createdAt) { static ReportDto from(Report r) { return new ReportDto(r.getId(), r.getTargetType(), r.getTargetId(), r.getReason(), r.getDetail(), r.getStatus(), r.getReporter().getDisplayName(), r.getCreatedAt().toString()); } }
    public record EventParticipantDto(Long id, Long userId, String displayName, String email, String status, String registeredAt, String checkedInAt) { static EventParticipantDto from(EventParticipant p) { return new EventParticipantDto(p.getId(), p.getUser().getId(), p.getUser().getDisplayName(), p.getUser().getEmail(), p.getStatus(), p.getRegisteredAt().toString(), p.getCheckedInAt() == null ? null : p.getCheckedInAt().toString()); } }

    private static List<String> splitTags(String tags) {
        if (tags == null || tags.isBlank()) return List.of();
        return java.util.Arrays.stream(tags.split(",")).map(String::trim).filter(s -> !s.isBlank()).toList();
    }
}
