package com.ecosort.server.api;

import com.ecosort.server.common.ApiException;
import com.ecosort.server.domain.*;
import com.ecosort.server.repository.*;
import com.ecosort.server.service.SessionUserService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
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
    private final PostCommentRepo comments;
    private final EventRepo events;
    private final EventParticipantRepo participants;
    private final PointTransactionRepo pointTransactions;

    public CommunityApiController(SessionUserService sessionUser, CommunityRepo communities, CommunityMemberRepo members, PostRepo posts, PostCommentRepo comments, EventRepo events, EventParticipantRepo participants, PointTransactionRepo pointTransactions) {
        this.sessionUser = sessionUser;
        this.communities = communities;
        this.members = members;
        this.posts = posts;
        this.comments = comments;
        this.events = events;
        this.participants = participants;
        this.pointTransactions = pointTransactions;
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
        member.setStatus("ACTIVE");
        CommunityMember saved = members.save(member);
        return CommunityDto.from(community, saved, members.countByCommunityAndStatus(community, "ACTIVE"));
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
        sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        return posts.findByCommunityAndStatusOrderByCreatedAtDesc(community, "APPROVED").stream().map(PostDto::from).toList();
    }

    @GetMapping("/communities/{communityId}/posts/pending")
    @Transactional(readOnly = true)
    public List<PostDto> listPendingPosts(@PathVariable Long communityId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Community community = findCommunity(communityId);
        requireModerator(community, user);
        return posts.findByCommunityAndStatusOrderByCreatedAtDesc(community, "PENDING").stream().map(PostDto::from).toList();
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
        return PostDto.from(posts.save(post));
    }

    @PostMapping("/posts/{postId}/approve")
    @Transactional
    public PostDto approvePost(@PathVariable Long postId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Post post = findPost(postId);
        requireModerator(post.getCommunity(), user);
        post.setStatus("APPROVED");
        post.setApprovedBy(user);
        post.setApprovedAt(LocalDateTime.now());
        post.touch();
        addPoints(post.getAuthor(), "POST_APPROVED", post.getId(), 5, "Bài viết được duyệt: " + post.getTitle());
        return PostDto.from(posts.save(post));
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
        return PostDto.from(posts.save(post));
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
        return events.findByCommunityOrderByStartTimeAsc(community).stream().map(e -> EventDto.from(e, participants.findByEventAndUser(e, user).orElse(null))).toList();
    }

    @PostMapping("/events/{eventId}/register")
    @Transactional
    public EventDto registerEvent(@PathVariable Long eventId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        CommunityEvent event = findEvent(eventId);
        requireActiveMember(event.getCommunity(), user);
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

    @PostMapping("/events/{eventId}/confirm-attendance")
    @Transactional
    public EventDto confirmAttendance(@PathVariable Long eventId, @Valid @RequestBody ConfirmAttendanceRequest body, HttpServletRequest request) {
        User moderator = sessionUser.requireUser(request);
        CommunityEvent event = findEvent(eventId);
        requireModerator(event.getCommunity(), moderator);
        User target = participants.findById(body.participantId()).map(EventParticipant::getUser).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Participant not found."));
        EventParticipant participant = participants.findByEventAndUser(event, target).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Participant not registered."));
        participant.setStatus("ATTENDED");
        participant.setCheckedInAt(LocalDateTime.now());
        participant.setConfirmedBy(moderator);
        participants.save(participant);
        addPoints(target, "EVENT_ATTENDED", event.getId(), event.getRewardPoints(), "Tham gia sự kiện: " + event.getTitle());
        return EventDto.from(event, participant);
    }

    private Community findCommunity(Long id) { return communities.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Community not found.")); }
    private Post findPost(Long id) { return posts.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Post not found.")); }
    private CommunityEvent findEvent(Long id) { return events.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Event not found.")); }

    private CommunityMember requireActiveMember(Community community, User user) {
        CommunityMember member = members.findByCommunityAndUser(community, user).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "You must join this community first."));
        if (!"ACTIVE".equals(member.getStatus())) throw new ApiException(HttpStatus.FORBIDDEN, "Membership is not active.");
        return member;
    }

    private void requireModerator(Community community, User user) {
        CommunityMember member = requireActiveMember(community, user);
        if (!isModeratorRole(member.getRole())) throw new ApiException(HttpStatus.FORBIDDEN, "Moderator permission required.");
    }

    private boolean isModeratorRole(String role) { return "OWNER".equals(role) || "ADMIN".equals(role) || "MODERATOR".equals(role); }

    private void addPoints(User user, String sourceType, Long sourceId, int points, String description) {
        if (points <= 0) return;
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
    public record ConfirmAttendanceRequest(Long participantId) {}

    public record UserDto(Long id, String displayName, String email, Integer totalPoints) { static UserDto from(User u) { return new UserDto(u.getId(), u.getDisplayName(), u.getEmail(), u.getTotalPoints()); } }
    public record CommunityDto(Long id, String name, String description, String category, String visibility, boolean joined, String role, long memberCount) { static CommunityDto from(Community c, CommunityMember m, long memberCount) { return new CommunityDto(c.getId(), c.getName(), c.getDescription(), c.getCategory(), c.getVisibility(), m != null && "ACTIVE".equals(m.getStatus()), m == null ? null : m.getRole(), memberCount); } }
    public record PostDto(Long id, Long communityId, String authorName, String type, String title, String content, String status, String createdAt, List<String> tags) { static PostDto from(Post p) { return new PostDto(p.getId(), p.getCommunity().getId(), p.getAuthor().getDisplayName(), p.getType(), p.getTitle(), p.getContent(), p.getStatus(), p.getCreatedAt().toString(), splitTags(p.getTags())); } }
    public record CommentDto(Long id, Long postId, String authorName, String content, String createdAt) { static CommentDto from(PostComment c) { return new CommentDto(c.getId(), c.getPost().getId(), c.getAuthor().getDisplayName(), c.getContent(), c.getCreatedAt().toString()); } }
    public record EventDto(Long id, Long communityId, String title, String description, String location, String startTime, Integer maxParticipants, Integer rewardPoints, String status, String participantStatus, Long participantId) { static EventDto from(CommunityEvent e, EventParticipant p) { return new EventDto(e.getId(), e.getCommunity().getId(), e.getTitle(), e.getDescription(), e.getLocation(), e.getStartTime().toString(), e.getMaxParticipants(), e.getRewardPoints(), e.getStatus(), p == null ? null : p.getStatus(), p == null ? null : p.getId()); } }

    private static List<String> splitTags(String tags) {
        if (tags == null || tags.isBlank()) return List.of();
        return java.util.Arrays.stream(tags.split(",")).map(String::trim).filter(s -> !s.isBlank()).toList();
    }
}
