package com.ecosort.server.api;

import com.ecosort.server.common.ApiException;
import com.ecosort.server.domain.CommunityMember;
import com.ecosort.server.domain.Post;
import com.ecosort.server.domain.PostReaction;
import com.ecosort.server.domain.User;
import com.ecosort.server.repository.CommunityMemberRepo;
import com.ecosort.server.repository.PostReactionRepo;
import com.ecosort.server.repository.PostRepo;
import com.ecosort.server.service.SessionUserService;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Locale;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class PostReactionApiController {
    private final SessionUserService sessionUser;
    private final PostRepo posts;
    private final PostReactionRepo reactions;
    private final CommunityMemberRepo members;

    public PostReactionApiController(SessionUserService sessionUser, PostRepo posts, PostReactionRepo reactions, CommunityMemberRepo members) {
        this.sessionUser = sessionUser;
        this.posts = posts;
        this.reactions = reactions;
        this.members = members;
    }

    @PostMapping("/posts/{postId}/reactions")
    @Transactional
    public PostReactionDto reactPost(@PathVariable Long postId, @RequestBody(required = false) ReactionRequest body, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Post post = findVisiblePost(postId);
        requireActiveMember(post, user);

        String type = normalizeReaction(body == null ? null : body.type());
        PostReaction reaction = reactions.findByPostAndUser(post, user).orElseGet(() -> {
            PostReaction created = new PostReaction();
            created.setPost(post);
            created.setUser(user);
            return created;
        });
        reaction.setType(type);
        reaction.touch();
        reactions.save(reaction);

        return new PostReactionDto(post.getId(), type, reactions.countByPost(post));
    }

    @DeleteMapping("/posts/{postId}/reactions/me")
    @Transactional
    public Map<String, Object> removeMyReaction(@PathVariable Long postId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        Post post = findVisiblePost(postId);
        requireActiveMember(post, user);
        reactions.deleteByPostAndUser(post, user);
        return Map.of("success", true, "reactionCount", reactions.countByPost(post));
    }

    private Post findVisiblePost(Long postId) {
        Post post = posts.findById(postId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Post not found."));
        if (!List.of("APPROVED", "PENDING").contains(post.getStatus())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Cannot react to this post.");
        }
        return post;
    }

    private void requireActiveMember(Post post, User user) {
        CommunityMember member = members.findByCommunityAndUser(post.getCommunity(), user)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "You must join this community first."));
        if (!"ACTIVE".equals(member.getStatus())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "Membership is not active.");
        }
    }

    private String normalizeReaction(String requested) {
        String type = requested == null ? "LIKE" : requested.trim().toUpperCase(Locale.ROOT);
        if (type.isBlank()) type = "LIKE";
        if (!List.of("LIKE", "LOVE", "CARE", "CLAP", "INSIGHTFUL").contains(type)) type = "LIKE";
        return type;
    }

    public record ReactionRequest(String type) {}
    public record PostReactionDto(Long postId, String type, long reactionCount) {}
}
