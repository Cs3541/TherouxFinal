/// A link shown on the Prep screen: a web page, a YouTube video or a
/// Spotify playlist.
///
/// Sources were chosen from universities, U.S. government career sites and
/// established career/HR organizations, and each link was checked when it
/// was added (December 2026).
class PrepResource {
  const PrepResource({
    required this.title,
    required this.source,
    required this.description,
    required this.url,
    this.youtubeId,
    this.isSpotify = false,
  });

  final String title;

  /// Who published it, e.g. "MIT Career Advising & Professional Development".
  final String source;

  /// One line on what the reader or viewer will get from it.
  final String description;
  final String url;

  /// Set for YouTube videos; used for the thumbnail.
  final String? youtubeId;

  /// True for Spotify playlists (shown with a Spotify-style card).
  final bool isSpotify;

  bool get isVideo => youtubeId != null;

  String? get thumbnailUrl =>
      youtubeId == null ? null : 'https://i.ytimg.com/vi/$youtubeId/hqdefault.jpg';

  static PrepResource _video({
    required String title,
    required String source,
    required String description,
    required String id,
  }) =>
      PrepResource(
        title: title,
        source: source,
        description: description,
        url: 'https://www.youtube.com/watch?v=$id',
        youtubeId: id,
      );

  static PrepResource _spotify({
    required String title,
    required String description,
    required String playlistId,
  }) =>
      PrepResource(
        title: title,
        source: 'Spotify',
        description: description,
        url: 'https://open.spotify.com/playlist/$playlistId',
        isSpotify: true,
      );
}

/// The links shown on the Prep screen.
class PrepResources {
  PrepResources._();

  /// Writing a good resume — academic and career/HR sources.
  static const List<PrepResource> resumeTips = [
    PrepResource(
      title: 'Resumes: Five steps to writing a great resume',
      source: 'MIT Career Advising & Professional Development',
      description: 'Tailor each resume to the job, keep a clean format, and '
          'lead bullets with action verbs and results.',
      url: 'https://capd.mit.edu/resources/resumes/',
    ),
    PrepResource(
      title: 'Introduction to and Expectations for Résumés',
      source: 'Purdue Online Writing Lab (OWL)',
      description: 'How long a résumé should be, how to make it easy to skim, '
          'and why to adapt it for each employer.',
      url: 'https://owl.purdue.edu/owl/job_search_writing/resumes_and_vitas/'
          'introduction.html',
    ),
    PrepResource(
      title: 'How to Write a Resume',
      source: 'The Career Center, University of Illinois',
      description: 'Section-by-section guidance, plus why to show creativity '
          'in content rather than design and get several reviews.',
      url: 'https://careercenter.illinois.edu/howtoresume',
    ),
    PrepResource(
      title: 'Resume Writing Guide',
      source: 'CareerOneStop (U.S. Department of Labor)',
      description: 'Step-by-step help writing each section of a resume, with '
          'examples and downloadable samples.',
      url: 'https://www.careeronestop.org/JobSearch/Resumes/ResumeGuide/'
          'introduction.aspx',
    ),
    PrepResource(
      title: 'Resume writing tips to stand out and earn interviews',
      source: 'Robert Half',
      description: 'A staffing firm\'s advice on writing for applicant '
          'tracking software and hiring managers.',
      url: 'https://www.roberthalf.com/us/en/insights/landing-job/'
          'how-to-write-a-good-resume',
    ),
  ];

  /// Doing well in an interview, from the candidate's side — web pages.
  static const List<PrepResource> interviewWeb = [
    PrepResource(
      title: 'Interviewing',
      source: 'Harvard Mignone Center for Career Success',
      description: 'What employers look for, and how to research, practice '
          'and prepare your own questions.',
      url: 'https://careerservices.fas.harvard.edu/resources/interviewing/',
    ),
    PrepResource(
      title: 'Preparing for Your Next Interview – 3 Tips for Success',
      source: 'MIT Career Advising & Professional Development',
      description: 'Research the employer, practice answers out loud, and '
          'plan logistics and attire ahead of time.',
      url: 'https://capd.mit.edu/resources/'
          'preparing-for-your-next-interview-3-tips-for-success/',
    ),
    PrepResource(
      title: 'Successful Interviewing',
      source: 'UCLA Career Center',
      description: 'Common interview formats and nine steps for before, '
          'during and after the interview.',
      url: 'https://career.ucla.edu/resources/successful-interviewing/',
    ),
    PrepResource(
      title: 'Interview tips',
      source: 'CareerOneStop (U.S. Department of Labor)',
      description: 'Preparing answers and questions, making a good '
          'impression on the day, and following up with a thank-you.',
      url: 'https://www.careeronestop.org/JobSearch/Interview/'
          'interview-tips.aspx',
    ),
    PrepResource(
      title: 'Employment interviewing: Seizing the opportunity and the job',
      source: 'U.S. Bureau of Labor Statistics – Career Outlook',
      description: 'Advice on preparing, handling the interview itself, and '
          'following up afterward.',
      url: 'https://www.bls.gov/careeroutlook/2016/article/'
          'employment-interviewing.htm',
    ),
  ];

  /// Doing well in an interview, from the candidate's side — YouTube.
  static final List<PrepResource> interviewVideos = [
    PrepResource._video(
      title: 'How to Ace an Interview: 5 Tips from a Harvard Career Advisor',
      source: 'Harvard Extension School',
      description: 'Research, practice, first impressions and following up, '
          'from a Harvard career advisor.',
      id: 'DHDrj0_bMQ0',
    ),
    PrepResource._video(
      title: 'Stand Out in a Job Interview | The Harvard Business Review Guide',
      source: 'Harvard Business Review',
      description: 'How to prepare, tell your story and make a strong '
          'impression.',
      id: 'ZU9x1vFx5lI',
    ),
    PrepResource._video(
      title: 'How to Prepare for a Job Interview: Common Questions, Body '
          'Language and Follow-Up',
      source: 'Indeed',
      description: 'A walkthrough of common questions, body language and '
          'what to do after the interview.',
      id: 'HG68Ymazo18',
    ),
    PrepResource._video(
      title: 'Tips to Ace Your Job Interviews | Indeed\'s Ultimate Interview '
          'Guide',
      source: 'Indeed',
      description: 'An all-round guide to interview best practices from '
          'Indeed\'s career coaches.',
      id: '3TnsIbJNm5E',
    ),
    PrepResource._video(
      title: 'S.T.A.R. Method: Behavioral Interview Preparation',
      source: 'Texas A&M Career Center',
      description: 'How to answer "tell me about a time when…" questions '
          'with Situation, Task, Action, Result.',
      id: 'nfIeJU97KKI',
    ),
  ];

  /// Motivation for job hunting and interviewing — TED talks on rejection,
  /// persistence, confidence and nerves.
  static final List<PrepResource> motivationVideos = [
    PrepResource._video(
      title: 'What I Learned from 100 Days of Rejection',
      source: 'Jia Jiang · TED',
      description: 'Seeking out "no" on purpose, and how it took the sting out '
          'of rejection — useful when applications go unanswered.',
      id: '-vZXgApsPCQ',
    ),
    PrepResource._video(
      title: 'Grit: The Power of Passion and Perseverance',
      source: 'Angela Lee Duckworth · TED',
      description: 'Why sticking with long-term goals matters as much as '
          'talent — for a job search that takes longer than hoped.',
      id: 'H14bBuluwB8',
    ),
    PrepResource._video(
      title: 'The Power of Believing That You Can Improve',
      source: 'Carol Dweck · TED',
      description: 'The "not yet" mindset: treating setbacks as part of '
          'learning rather than a verdict.',
      id: '_X0mgOOSpLU',
    ),
    PrepResource._video(
      title: 'How to Make Stress Your Friend',
      source: 'Kelly McGonigal · TED',
      description: 'Rethinking the racing heart before a big moment, like an '
          'interview, as your body getting ready.',
      id: 'RcGyVTAoXEU',
    ),
    PrepResource._video(
      title: 'Your Body Language May Shape Who You Are',
      source: 'Amy Cuddy · TED',
      description: 'On presence and confidence going into high-stakes '
          'situations such as job interviews.',
      id: 'Ks-_Mh1QhMc',
    ),
  ];

  /// Stress management — Spotify's own playlists.
  static final List<PrepResource> stressPlaylists = [
    PrepResource._spotify(
      title: 'Nature Sounds',
      description: 'Rain, water and outdoor ambience for winding down.',
      playlistId: '37i9dQZF1DX4PP3DA4J0N8',
    ),
    PrepResource._spotify(
      title: 'White Noise 10 Hours',
      description: 'Steady white noise for focus or sleep.',
      playlistId: '37i9dQZF1DWUZ5bk6qqDSy',
    ),
    PrepResource._spotify(
      title: 'Peaceful Meditation',
      description: 'Calm ambient music for meditation and relaxation.',
      playlistId: '37i9dQZF1DWZqd5JICZI0u',
    ),
  ];

  /// Stress management — guided meditation, tapping and affirmations.
  static final List<PrepResource> stressVideos = [
    PrepResource._video(
      title: 'Guided Visualization: Dealing with Stress',
      source: 'National Institute of Mental Health (NIMH)',
      description: 'An NIMH psychologist explains stress, then leads a '
          'calming guided visualization.',
      id: 'Dq9odPtHbcg',
    ),
    PrepResource._video(
      title: '10-Minute Meditation for Anxiety',
      source: 'Goodful',
      description: 'A guided meditation for settling anxious thoughts.',
      id: 'O-6f5wQXSu8',
    ),
    PrepResource._video(
      title: '5-Minute Meditation You Can Do Anywhere',
      source: 'Goodful',
      description: 'A short guided reset — handy right before an interview.',
      id: 'inpok4MKVLM',
    ),
    PrepResource._video(
      title: 'Freaking Out - Tapping with Brad Yates',
      source: 'Brad Yates · Tap with Brad',
      description: 'A follow-along EFT tapping session for moments of panic '
          'or overwhelm.',
      id: 'iKD3uPPpDsc',
    ),
    PrepResource._video(
      title: '5 Minute Confidence Affirmations for Success and Positive '
          'Thinking',
      source: 'Bob Baker Affirmations',
      description: 'Spoken "I am" affirmations to build confidence.',
      id: 'Rgu0omBldxE',
    ),
  ];
}
